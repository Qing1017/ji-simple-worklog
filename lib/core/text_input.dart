import 'package:flutter/services.dart';

/// 文字类输入（名称 / 备注 / 账号 / 密码）统一使用的过滤器。
///
/// 只挡换行符，中文、英文、数字、**空格**、标点全部放行。
/// 特意用 deny 而不是 allow 白名单：白名单在中文输入法组词阶段逐字过滤，
/// 容易把用于确认候选词的空格一起吞掉。
final List<TextInputFormatter> plainTextFormatters =
    List<TextInputFormatter>.unmodifiable(<TextInputFormatter>[
      FilteringTextInputFormatter.deny(RegExp(r'[\r\n]')),
    ]);

/// 清理用户输入：只去掉首尾空白，字符串中间的空格原样保留。
///
/// 例如「正班 8小时」→「正班 8小时」；「  月度 饭补  」→「月度 饭补」。
String cleanUserText(String raw) => raw.trim();