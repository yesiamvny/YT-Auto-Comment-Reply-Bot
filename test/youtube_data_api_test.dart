import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:youtube_comment_replier/services/youtube_data_api.dart';

http.Response jsonResponse(Object body, [int statusCode = 200]) {
  return http.Response(jsonEncode(body), statusCode, headers: <String, String>{'content-type': 'application/json'});
}

YouTubeDataApiClient apiWithHandler(
  Future<http.Response> Function(http.Request request) handler, {
  Future<String?> Function()? refresh,
}) {
  return YouTubeDataApiClient(
    accessTokenProvider: () async => 'fake-access-token',
    refreshAccessTokenProvider: refresh,
    httpClient: MockClient(handler),
  );
}

void main() {
  group('channels.list', () {
    test('auto-detects my channel ID, title, uploads playlist; requests contentDetails+snippet+mine', () async {
      http.Request? captured;
      final api = apiWithHandler((request) async {
        captured = request;
        return jsonResponse(<String, dynamic>{
          'items': <dynamic>[
            <String, dynamic>{
              'id': 'UC_MY_CHANNEL',
              'snippet': <String, dynamic>{'title': 'My Channel'},
              'contentDetails': <String, dynamic>{
                'relatedPlaylists': <String, dynamic>{'uploads': 'UU_UPLOADS'},
              },
            },
          ],
        });
      });

      final channel = await api.getMyChannel();
      expect(channel.id, 'UC_MY_CHANNEL');
      expect(channel.title, 'My Channel');
      expect(channel.uploadsPlaylistId, 'UU_UPLOADS');
      expect(captured?.url.path, endsWith('/youtube/v3/channels'));
      expect(captured?.url.queryParameters['part'], 'contentDetails,snippet');
      expect(captured?.url.queryParameters['mine'], 'true');
      expect(captured?.headers['Authorization'], 'Bearer fake-access-token');
      expect(captured?.headers['Authorization'], isNot(contains('refresh')));
    });

    test('no channel returns a safe API error', () async {
      final api = apiWithHandler((request) async => jsonResponse(<String, dynamic>{'items': <dynamic>[]}));
      await expectLater(api.getMyChannel(), throwsA(isA<YouTubeApiException>()));
    });
  });

  group('uploads playlist scanning', () {
    test('lists uploads; max_videos_to_check=0 paginates all; duplicates skipped', () async {
      final requestedUrls = <Uri>[];
      final api = apiWithHandler((request) async {
        requestedUrls.add(request.url);
        final pageToken = request.url.queryParameters['pageToken'];
        if (pageToken == null) {
          return jsonResponse(<String, dynamic>{
            'items': <dynamic>[
              playlistItem('v1'),
              playlistItem('v2'),
              playlistItem('v1'),
            ],
            'nextPageToken': 'page2',
          });
        }
        return jsonResponse(<String, dynamic>{
          'items': <dynamic>[playlistItem('v3'), playlistItem('v4')],
        });
      });

      final videos = await api.listUploadVideoIds(uploadsPlaylistId: 'UPLOADS', maxVideosToCheck: 0);
      expect(videos, <String>['v1', 'v2', 'v3', 'v4']);
      expect(requestedUrls, hasLength(2));
      expect(requestedUrls.first.queryParameters['part'], 'snippet,contentDetails');
      expect(requestedUrls.first.queryParameters['playlistId'], 'UPLOADS');
      expect(requestedUrls.first.queryParameters['maxResults'], '50');
      expect(requestedUrls[1].queryParameters['pageToken'], 'page2');
    });

    test('positive max_videos_to_check stops at limit; 0 is not treated as empty', () async {
      final api = apiWithHandler((request) async {
        return jsonResponse(<String, dynamic>{
          'items': <dynamic>[playlistItem('v1'), playlistItem('v2'), playlistItem('v3')],
          'nextPageToken': 'more',
        });
      });

      expect(await api.listUploadVideoIds(uploadsPlaylistId: 'UPLOADS', maxVideosToCheck: 2), <String>['v1', 'v2']);
    });

    test('positive limit does not request another page after reaching total', () async {
      var calls = 0;
      final api = apiWithHandler((request) async {
        calls++;
        return jsonResponse(<String, dynamic>{'items': <dynamic>[playlistItem('v1'), playlistItem('v2')], 'nextPageToken': 'x'});
      });
      expect(await api.listUploadVideoIds(uploadsPlaylistId: 'UPLOADS', maxVideosToCheck: 1), <String>['v1']);
      expect(calls, 1);
    });
  });

  group('commentThreads.list', () {
    test('requests part=snippet, videoId, maxResults, order=time; max_comments_per_video=0 all pages', () async {
      final requestedUrls = <Uri>[];
      final api = apiWithHandler((request) async {
        requestedUrls.add(request.url);
        if (request.url.queryParameters['pageToken'] == null) {
          return jsonResponse(<String, dynamic>{
            'items': <dynamic>[commentThread('c1'), commentThread('c2'), commentThread('c1')],
            'nextPageToken': 'next',
          });
        }
        return jsonResponse(<String, dynamic>{'items': <dynamic>[commentThread('c3')]});
      });

      final comments = await api.listTopLevelComments(videoId: 'v1', maxCommentsPerVideo: 0);
      expect(comments.map((comment) => comment.id), <String>['c1', 'c2', 'c3']);
      expect(requestedUrls, hasLength(2));
      expect(requestedUrls.first.queryParameters['part'], 'snippet');
      expect(requestedUrls.first.queryParameters['videoId'], 'v1');
      expect(requestedUrls.first.queryParameters['order'], 'time');
      expect(requestedUrls.first.queryParameters['maxResults'], '100');
      expect(requestedUrls.first.queryParameters['pageToken'], isNull);
      expect(requestedUrls[1].queryParameters['pageToken'], 'next');
    });

    test('positive max_comments_per_video caps total; maps text, author, my-channel fields', () async {
      final api = apiWithHandler((request) async {
        return jsonResponse(<String, dynamic>{
          'items': <dynamic>[commentThread('c1'), commentThread('c2'), commentThread('c3')],
          'nextPageToken': 'more',
        });
      });

      final comments = await api.listTopLevelComments(videoId: 'v1', maxCommentsPerVideo: 2);
      expect(comments, hasLength(2));
      expect(comments.first.text, 'c1 text');
      expect(comments.first.authorChannelId, 'UC_OTHER');
      expect(comments.first.authorDisplayName, 'Viewer');
      expect(comments.first.videoId, 'v1');
    });

    test('commentsDisabled error is a distinguishable per-video error', () async {
      final api = apiWithHandler((request) async {
        return jsonResponse(<String, dynamic>{
          'error': <String, dynamic>{
            'message': 'Comments disabled',
            'errors': <dynamic>[
              <String, dynamic>{'reason': 'commentsDisabled'},
            ],
          },
        }, 403);
      });
      await expectLater(api.listTopLevelComments(videoId: 'v1'), throwsA(isA<CommentsDisabledException>()));
    });
  });

  group('comments.list(parentId=...) existing own-channel replies', () {
    test('checks authorChannelId.value across pages for own-channel reply', () async {
      final requestedUrls = <Uri>[];
      final api = apiWithHandler((request) async {
        requestedUrls.add(request.url);
        if (request.url.queryParameters['pageToken'] == null) {
          return jsonResponse(<String, dynamic>{
            'items': <dynamic>[reply('r1', 'UC_OTHER')],
            'nextPageToken': 'p2',
          });
        }
        return jsonResponse(<String, dynamic>{'items': <dynamic>[reply('r2', 'UC_MY_CHANNEL')]});
      });

      final hasOwnReply = await api.hasOwnChannelReply(commentId: 'parent1', myChannelId: 'UC_MY_CHANNEL');
      expect(hasOwnReply, isTrue);
      expect(requestedUrls.first.queryParameters['part'], 'snippet');
      expect(requestedUrls.first.queryParameters['parentId'], 'parent1');
      expect(requestedUrls.first.queryParameters['maxResults'], '100');
      expect(requestedUrls[1].queryParameters['pageToken'], 'p2');
    });

    test('returns false when only other-channel replies exist', () async {
      final api = apiWithHandler((request) async => jsonResponse(<String, dynamic>{'items': <dynamic>[reply('r1', 'UC_OTHER')]}));
      expect(await api.hasOwnChannelReply(commentId: 'parent1', myChannelId: 'UC_MY_CHANNEL'), isFalse);
    });
  });

  group('comments.insert', () {
    test('posts part=snippet body.snippet.parentId + body.snippet.textOriginal', () async {
      http.Request? captured;
      final api = apiWithHandler((request) async {
        captured = request;
        return jsonResponse(<String, dynamic>{'id': 'insertedReplyId'});
      });

      final insertedId = await api.insertReply(parentId: 'comment1', textOriginal: 'Thanks for watching!');
      expect(insertedId, 'insertedReplyId');
      expect(captured?.method, 'POST');
      expect(captured?.url.queryParameters['part'], 'snippet');
      expect(captured?.headers['Content-Type'], 'application/json; charset=utf-8');

      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      final snippet = body['snippet'] as Map<String, dynamic>;
      expect(snippet['parentId'], 'comment1');
      expect(snippet['textOriginal'], 'Thanks for watching!');
      expect(snippet, isNot(contains('apiKey')));
      expect(snippet, isNot(contains('clientSecret')));
    });
  });

  group('errors', () {
    test('quota errors map; rate limit map; API error map', () {
      expect(
        mapYouTubeError(403, jsonEncode(<String, dynamic>{'error': <String, dynamic>{'message': 'quota', 'errors': <dynamic>[<String, dynamic>{'reason': 'quotaExceeded'}]}})),
        isA<QuotaExceededException>(),
      );
      expect(mapYouTubeError(429, '{}'), isA<QuotaExceededException>());
      expect(mapYouTubeError(500, jsonEncode(<String, dynamic>{'error': <String, dynamic>{'message': 'server'}})), isA<YouTubeApiException>());
    });

    test('commentRejected, invalidComment, insufficientPermissions map safely', () {
      expect(mapYouTubeError(403, reasonBody('commentRejected')), isA<CommentRejectedException>());
      expect(mapYouTubeError(400, reasonBody('invalidComment')), isA<InvalidCommentException>());
      expect(mapYouTubeError(403, reasonBody('insufficientPermissions')), isA<InsufficientPermissionsException>());
    });

    test('offline/network failures throw OfflineException, not crash', () async {
      final api = YouTubeDataApiClient(
        accessTokenProvider: () async => 'fake-access-token',
        httpClient: MockClient((request) async => throw http.ClientException('offline')),
      );
      await expectLater(api.getMyChannel(), throwsA(isA<OfflineException>()));
    });

    test('unauthorized retries once after token refresh; retry success', () async {
      var calls = 0;
      var refreshes = 0;
      final api = apiWithHandler(
        (request) async {
          calls++;
          if (calls == 1) return jsonResponse(<String, dynamic>{}, 401);
          return jsonResponse(<String, dynamic>{
            'items': <dynamic>[
              <String, dynamic>{
                'id': 'UC',
                'snippet': <String, dynamic>{'title': 'C'},
                'contentDetails': <String, dynamic>{'relatedPlaylists': <String, dynamic>{'uploads': 'U'}},
              },
            ],
          });
        },
        refresh: () async {
          refreshes++;
          return 'new-fake-access-token';
        },
      );
      expect((await api.getMyChannel()).id, 'UC');
      expect(refreshes, 1);
      expect(calls, 2);
    });

    test('unauthorized retries at most once; second unauthorized becomes AuthExpiredException', () async {
      var calls = 0;
      var refreshes = 0;
      final api = apiWithHandler(
        (request) async {
          calls++;
          return jsonResponse(<String, dynamic>{}, 401);
        },
        refresh: () async {
          refreshes++;
          return 'new-fake-access-token';
        },
      );

      await expectLater(api.getMyChannel(), throwsA(isA<AuthExpiredException>()));
      expect(calls, 2);
      expect(refreshes, 1);
    });

    test('unauthorized without refresh token becomes AuthExpiredException', () async {
      final api = apiWithHandler((request) async => jsonResponse(<String, dynamic>{}, 401));
      await expectLater(api.getMyChannel(), throwsA(isA<AuthExpiredException>()));
    });

    test('no access token fails safely without sending request', () async {
      var called = false;
      final api = YouTubeDataApiClient(
        accessTokenProvider: () async => null,
        httpClient: MockClient((request) async {
          called = true;
          return jsonResponse(<String, dynamic>{});
        }),
      );
      await expectLater(api.getMyChannel(), throwsA(isA<AuthExpiredException>()));
      expect(called, isFalse);
    });
  });
}

Map<String, dynamic> playlistItem(String videoId) => <String, dynamic>{
      'snippet': <String, dynamic>{'resourceId': <String, dynamic>{'videoId': videoId}},
      'contentDetails': <String, dynamic>{'videoId': videoId},
    };

Map<String, dynamic> commentThread(String id) => <String, dynamic>{
      'snippet': <String, dynamic>{
        'videoId': 'v1',
        'canReply': true,
        'topLevelComment': <String, dynamic>{
          'id': id,
          'snippet': <String, dynamic>{
            'videoId': 'v1',
            'authorChannelId': <String, dynamic>{'value': 'UC_OTHER'},
            'authorDisplayName': 'Viewer',
            'textOriginal': '$id text',
            'publishedAt': '2026-01-02T03:04:05Z',
          },
        },
      },
    };

Map<String, dynamic> reply(String id, String authorChannelId) => <String, dynamic>{
      'id': id,
      'snippet': <String, dynamic>{
        'parentId': 'parent1',
        'authorChannelId': <String, dynamic>{'value': authorChannelId},
        'textOriginal': 'reply',
      },
    };

String reasonBody(String reason) => jsonEncode(<String, dynamic>{
      'error': <String, dynamic>{
        'message': 'YouTube error',
        'errors': <dynamic>[
          <String, dynamic>{'reason': reason},
        ],
      },
    });
