#import <UIKit/UIKit.h>
#import "TweakCore.h"

@implementation CalculatorProHistoryVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"历史记录";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(done)];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"清空" style:UIBarButtonItemStylePlain target:self action:@selector(clearAll)];
    self.tableView.estimatedRowHeight = 60;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
}
- (void)done { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)clearAll {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"清空历史" message:@"确定要删除全部历史记录吗？" preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"清空" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){
        [[CalculatorProManager shared] clearAll];
        [self.tableView reloadData];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)sec {
    return [[[CalculatorProManager shared] history] count];
}
- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    static NSString *cid = @"cph";
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:cid];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cid];
        cell.textLabel.numberOfLines = 0;
        cell.detailTextLabel.numberOfLines = 0;
        cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
        UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(longPress:)];
        [cell addGestureRecognizer:lp];
    }
    NSDictionary *e = [[[CalculatorProManager shared] history] objectAtIndex:ip.row];
    cell.textLabel.text = [NSString stringWithFormat:@"= %@", e[@"result"] ?: @""];
    NSString *note = e[@"note"];
    NSString *detail = e[@"expr"] ?: @"";
    if (note.length) detail = [NSString stringWithFormat:@"%@\n📝 %@", detail, note];
    cell.detailTextLabel.text = detail;
    return cell;
}
- (void)longPress:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    CGPoint p = [g locationInView:self.tableView];
    NSIndexPath *ip = [self.tableView indexPathForRowAtPoint:p];
    if (!ip) return;
    NSDictionary *e = [[[CalculatorProManager shared] history] objectAtIndex:ip.row];
    NSString *r = e[@"result"] ?: @"";
    if (r.length) {
        [UIPasteboard generalPasteboard].string = r;
        [self flash:@"已复制结果"];
    }
}
- (void)flash:(NSString *)msg {
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 220, 40)];
    l.text = msg; l.textAlignment = NSTextAlignmentCenter;
    l.backgroundColor = [UIColor colorWithWhite:0 alpha:0.75];
    l.textColor = [UIColor whiteColor]; l.layer.cornerRadius = 12; l.clipsToBounds = YES;
    l.center = CGPointMake(self.view.bounds.size.width/2, self.view.bounds.size.height*0.35);
    [self.view addSubview:l];
    [UIView animateWithDuration:1.2 animations:^{ l.alpha = 0; } completion:^(BOOL f){ [l removeFromSuperview]; }];
}
- (UISwipeActionsConfiguration *)tableView:(UITableView *)tv trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)ip {
    UIContextualAction *note = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:@"备注" handler:^(UIContextualAction *a, UIView *v, void (^done)(BOOL)){
        NSDictionary *e = [[[CalculatorProManager shared] history] objectAtIndex:ip.row];
        UIAlertController *al = [UIAlertController alertControllerWithTitle:@"添加备注" message:e[@"expr"] ?: @"" preferredStyle:UIAlertControllerStyleAlert];
        [al addTextFieldWithConfigurationHandler:^(UITextField *tf){ tf.text = e[@"note"] ?: @""; tf.placeholder = @"输入备注"; }];
        [al addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x){ done(NO); }]];
        [al addAction:[UIAlertAction actionWithTitle:@"保存" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){
            UITextField *tf = al.textFields.firstObject;
            [[CalculatorProManager shared] setNote:tf.text at:ip.row];
            [self.tableView reloadData];
            done(YES);
        }]];
        [self presentViewController:al animated:YES completion:nil];
    }];
    note.backgroundColor = [UIColor systemOrangeColor];
    UIContextualAction *del = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"删除" handler:^(UIContextualAction *a, UIView *v, void (^done)(BOOL)){
        [[CalculatorProManager shared] removeAt:ip.row];
        [self.tableView deleteRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationAutomatic];
        done(YES);
    }];
    return [UISwipeActionsConfiguration configurationWithActions:@[del, note]];
}
@end
