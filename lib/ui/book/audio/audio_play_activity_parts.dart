part of 'audio_play_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。

/// 显示加入书架提示对话框（对应原项目 AudioPlayActivity.finish 中的 alert）
Future<void> _showAddToShelfDialogImpl({
  required BuildContext context,
  required _AudioPlayActivityState state,
}) async {
  final book = state.ref.read(audioPlayProvider).book;
  if (book == null) return;

  await showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('add_to_bookshelf'.getString(context)),
      content: Text(
        AppI18n.tFormat('add_to_bookshelf_confirm_arg', [book.name]),
      ),
      actions: [
        // 不加入（对应原项目 noButton -> viewModel.removeFromBookshelf { super.finish() }）
        TextButton(
          onPressed: () async {
            Navigator.of(ctx).pop();
            await state.ref
                .read(audioPlayViewModelProvider(state.widget.bookUrl).notifier)
                .removeFromBookshelf();
            if (state.mounted) {
              Navigator.of(state.context).pop();
            }
          },
          child: Text('not_add'.getString(context)),
        ),
        // 加入书架（对应原项目 okButton -> book.removeType(notShelf); book.save(); inBookshelf=true）
        TextButton(
          onPressed: () async {
            Navigator.of(ctx).pop();
            book.removeType([BookType.notShelf]);
            await appDb.bookDao.updateBook(book: book);
            state._inBookshelf = true;
            state._requestRebuild();
          },
          child: Text('add'.getString(context)),
        ),
      ],
    ),
  );
}

/// 显示定时关闭对话框（对应原项目 TimerSliderPopup）
///
/// 使用 Slider 实时调整定时时间，滑动时立即调用 AudioPlay.setTimer
Future<void> _showTimerDialogImpl({
  required BuildContext context,
  required _AudioPlayActivityState state,
}) async {
  final notifier = state.ref.read(audioPlayProvider.notifier);
  var minutes = notifier.timeMinute;

  await showDialog(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        return AlertDialog(
          title: Text('timer_off'.getString(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppI18n.tFormat('minutes_arg', [minutes]),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              // 对应原项目 TimerSliderPopup 的 SeekBar，max = 180
              Slider(
                value: minutes.toDouble(),
                max: 180,
                divisions: 180,
                // 对应原项目 onProgressChanged: if (fromUser) AudioPlay.setTimer(progress)
                // 滑动时实时调用 setTimer，无需点击"确定"
                onChanged: (value) {
                  setState(() {
                    minutes = value.toInt();
                  });
                  notifier.setTimer(minutes);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('close'.getString(context)),
            ),
          ],
        );
      },
    ),
  );
}
