import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_comment_replier/models/reply_rules.dart';

void main() {
  group('keyword|reply parsing', () {
    test('parses one keyword and reply per line, blank lines, first pipe only', () {
      final result = parseKeywordReplyLines(
        'hello|Hi there\nPRICE | See price | details\n\nBROKEN\n|missing keyword\nmissing reply|',
      );

      expect(result.validRules, hasLength(2));
      expect(result.validRules[0].keyword, 'hello');
      expect(result.validRules[0].reply, 'Hi there');
      expect(result.validRules[1].keyword, 'PRICE');
      expect(result.validRules[1].reply, 'See price | details');
      expect(result.invalidLines.map((line) => line.lineNumber), <int>[4, 5, 6]);
    });

    test('invalid lines are reported, not silently discarded for validation', () {
      final result = parseKeywordReplyLines('good|reply\nbad line');
      expect(result.validRules.single.keyword, 'good');
      expect(result.invalidLines.single.lineNumber, 2);
      expect(result.isValid, isFalse);
    });
  });

  group('reply matching', () {
    const rules = ReplyRules(
      keywordReplies: <KeywordReplyRule>[
        KeywordReplyRule(keyword: 'Price', reply: 'Matching price reply.'),
        KeywordReplyRule(keyword: 'pricing', reply: 'Matching pricing reply.'),
        KeywordReplyRule(keyword: 'Thanks', reply: 'Matching thanks reply.'),
      ],
      defaultReply: 'Thanks for watching!',
    );

    test('keyword matching is case-insensitive substring', () {
      expect(findMatchingKeyword('Can you tell me the PRICE please?', rules.keywordReplies)?.reply,
          'Matching price reply.');
      expect(findMatchingKeyword('What is your pricing model?', rules.keywordReplies)?.reply,
          'Matching pricing reply.'); // first matching keyword in list order wins only if earlier keyword absent
      expect(findMatchingKeyword('thanks for the video', rules.keywordReplies)?.reply,
          'Matching thanks reply.');
    });

    test('first matching keyword in list order wins', () {
      const comment = 'What is your price and pricing?';

      const ordered = ReplyRules(
        keywordReplies: <KeywordReplyRule>[
          KeywordReplyRule(keyword: 'price', reply: 'first'),
          KeywordReplyRule(keyword: 'pricing', reply: 'second'),
        ],
        defaultReply: 'Thanks for watching!',
      );
      expect(replyForComment(comment, ordered), 'first');

      const reordered = ReplyRules(
        keywordReplies: <KeywordReplyRule>[
          KeywordReplyRule(keyword: 'pricing', reply: 'pricing first'),
          KeywordReplyRule(keyword: 'price', reply: 'price second'),
        ],
        defaultReply: 'Thanks for watching!',
      );
      expect(replyForComment(comment, reordered), 'pricing first');
    });

    test('matching keyword sends matching reply; otherwise default_reply', () {
      expect(replyForComment('PLEASE show PRICE details', rules), 'Matching price reply.');
      expect(replyForComment('I have no matching keyword', rules), 'Thanks for watching!');
    });

    test('default reply value required by project', () {
      expect(ReplyRules.defaults().defaultReply, 'Thanks for watching!');
    });
  });
}
