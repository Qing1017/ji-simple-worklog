/// 名称展示兜底。
///
/// 允许把名称存成纯空格（例如用户只想占位），但纯空格在列表里是看不见的，
/// 用户会以为数据丢了，所以展示层统一替换成「[空格]」占位。
String displayName(String raw) => raw.trim().isEmpty ? '[空格]' : raw;

/// 名称是否只有空白字符。
bool isBlankName(String raw) => raw.trim().isEmpty;