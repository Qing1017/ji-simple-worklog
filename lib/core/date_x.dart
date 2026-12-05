/// 日期口径：所有“某一天”都以当地日期的 UTC 零点入库，
/// 聚合一律用 [start, end) 半开区间，避免时区和夏令时漂移。
library;

DateTime utcDay(DateTime time) => DateTime.utc(time.year, time.month, time.day);

DateTime monthStart(DateTime time) => DateTime.utc(time.year, time.month, 1);

DateTime nextMonthStart(DateTime monthStartDate) =>
    DateTime.utc(monthStartDate.year, monthStartDate.month + 1, 1);

DateTime yearStart(DateTime time) => DateTime.utc(time.year, 1, 1);

DateTime nextYearStart(DateTime yearStartDate) =>
    DateTime.utc(yearStartDate.year + 1, 1, 1);

String monthLabel(DateTime date) => '${date.year}年${date.month}月';

String dateLabel(DateTime date) => '${date.month}月${date.day}日';

String ymdOf(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

int dayKeyOf(DateTime date) => date.year * 10000 + date.month * 100 + date.day;

bool isSameDay(DateTime a, DateTime b) => dayKeyOf(a) == dayKeyOf(b);
