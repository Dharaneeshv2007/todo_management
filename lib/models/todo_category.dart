enum TodoCategory {
  general('General'),
  college('College'),
  work('Work'),
  personal('Personal'),
  health('Health'),
  shopping('Shopping');

  const TodoCategory(this.label);

  final String label;
}
