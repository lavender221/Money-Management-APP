/// 把資料庫存的「分」轉成畫面顯示用的「元」字串。整數金額不顯示小數點。
String formatCentsAsYuan(int cents) {
  final yuan = cents / 100;
  return yuan == yuan.roundToDouble()
      ? yuan.toStringAsFixed(0)
      : yuan.toStringAsFixed(2);
}
