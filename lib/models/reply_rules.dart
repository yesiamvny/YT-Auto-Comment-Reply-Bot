import 'dart:convert';

/// One case-insensitive substring keyword and the reply to send when it matches.
class KeywordReplyRule {
  const KeywordReplyRule({required this.keyword, required this.reply});

  final String keyword;
  final String reply;

  Map<String, String> toJson() => <String, String>{
        'keyword': keyword,
        'reply': reply,
      };

  static KeywordReplyRule fromJson(Map<String, dynamic> json) {
    return KeywordReplyRule(
      keyword: json['keyword'] as String? ?? '',
      reply: json['reply'] as String? ?? '',
    );
  }
}

class InvalidKeywordReplyLine {
  const InvalidKeywordReplyLine({required this.lineNumber, required this.text});

  final int lineNumber;
  final String text;
}

class KeywordReplyParseResult {
  const KeywordReplyParseResult({
    required this.validRules,
    required this.invalidLines,
  });

  final List<KeywordReplyRule> validRules;
  final List<InvalidKeywordReplyLine> invalidLines;

  bool get isValid => invalidLines.isEmpty;
}

/// Replies are configured as one `keyword|reply` pair per line.
///
/// Only the first `|` separates keyword and reply, so replies may contain `|`.
/// Blank lines are ignored. Keyword matching itself is case-insensitive
/// substring matching, not regular expression matching.
KeywordReplyParseResult parseKeywordReplyLines(String input) {
  final validRules = <KeywordReplyRule>[];
  final invalidLines = <InvalidKeywordReplyLine>[];
  final lines = const LineSplitter().convert(input);

  for (var i = 0; i < lines.length; i++) {
    final rawLine = lines[i];
    final trimmedLine = rawLine.trim();
    if (trimmedLine.isEmpty) {
      continue;
    }

    final separatorIndex = trimmedLine.indexOf('|');
    if (separatorIndex < 0) {
      invalidLines.add(InvalidKeywordReplyLine(lineNumber: i + 1, text: rawLine));
      continue;
    }

    final keyword = trimmedLine.substring(0, separatorIndex).trim();
    final reply = trimmedLine.substring(separatorIndex + 1).trim();
    if (keyword.isEmpty || reply.isEmpty) {
      invalidLines.add(InvalidKeywordReplyLine(lineNumber: i + 1, text: rawLine));
      continue;
    }

    validRules.add(KeywordReplyRule(keyword: keyword, reply: reply));
  }

  return KeywordReplyParseResult(validRules: validRules, invalidLines: invalidLines);
}

KeywordReplyRule? findMatchingKeyword(
  String commentText,
  List<KeywordReplyRule> keywordReplies,
) {
  final lowerCaseComment = commentText.toLowerCase();
  for (final rule in keywordReplies) {
    final keyword = rule.keyword.trim().toLowerCase();
    if (keyword.isNotEmpty && lowerCaseComment.contains(keyword)) {
      return rule;
    }
  }
  return null;
}

String replyForComment(String commentText, ReplyRules rules) {
  return findMatchingKeyword(commentText, rules.keywordReplies)?.reply ??
      rules.defaultReply;
}

class ReplyRules {
  const ReplyRules({
    required this.keywordReplies,
    required this.defaultReply,
  });

  static const defaultReplyText = 'Thanks for watching!';

  final List<KeywordReplyRule> keywordReplies;
  final String defaultReply;

  factory ReplyRules.defaults() => const ReplyRules(
        keywordReplies: <KeywordReplyRule>[],
        defaultReply: defaultReplyText,
      );

  factory ReplyRules.fromKeywordReplyText(
    String keywordReplyText,
    String defaultReply,
  ) {
    return ReplyRules(
      keywordReplies: parseKeywordReplyLines(keywordReplyText).validRules,
      defaultReply: defaultReply,
    );
  }

  String serializeKeywordReplies() {
    return keywordReplies
        .map((rule) => '${rule.keyword}|${rule.reply}')
        .join('\n');
  }

  ReplyRules copyWith({
    List<KeywordReplyRule>? keywordReplies,
    String? defaultReply,
  }) {
    return ReplyRules(
      keywordReplies: keywordReplies ?? this.keywordReplies,
      defaultReply: defaultReply ?? this.defaultReply,
    );
  }
}
