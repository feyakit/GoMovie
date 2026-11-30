import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gomovie_app/drama_details.dart';
import 'package:gomovie_app/models.dart';
import 'package:gomovie_app/ui/app_scope.dart';
import 'package:gomovie_app/ui/detail/detail_episode_grid.dart';
import 'package:gomovie_app/ui/detail/detail_metrics.dart';
import 'package:gomovie_app/ui/detail/detail_routes.dart';
import 'package:flutter/services.dart';
import 'package:gomovie_app/ui/detail/television_detail.dart';
import 'package:gomovie_app/ui/netdisk/netdisk_page.dart';
import 'package:gomovie_app/ui/player/episode_grid.dart';
import 'package:gomovie_app/ui/player/playback_file_label.dart';
import 'package:gomovie_app/ui/player/television_episode_panel.dart';

import 'support/fakes.dart';

const _chunk = '范闲夜探皇宫并与庆帝对质国语粤语双语中英字幕完整未删减';

const longName =
    '[4.28GB] 庆余年第二季 Joy.of.Life.S02E18.2160p.HDR10.DoVi '
    '$_chunk$_chunk$_chunk$_chunk$_chunk$_chunk$_chunk$_chunk.mkv';

const secondName =
    '[1.06GB] 庆余年第二季 Joy.of.Life.S02E19.1080p '
    '$_chunk$_chunk$_chunk$_chunk.mkv';

const thirdName = '[860MB] 庆余年第二季.S02E20.特别篇.范闲与庆帝夜谈.mkv';

Episode namedEpisode(int number, String title, {bool netdisk = true}) =>
    Episode({
      'title': title,
      'currentEpisode': number,
      if (netdisk)
        'videoUrl': 'netdisk:${number - 1}|https://pan.quark.cn/s/abc',
      if (netdisk) 'source': 'quark',
    }, number);

List<Episode> get longEpisodes => [
  namedEpisode(1, '夸克网盘 · $longName'),
  namedEpisode(2, '夸克网盘 · $secondName'),
  namedEpisode(3, '夸克网盘 · $thirdName'),
];

List<Episode> numericEpisodes(int count) => [
  for (var number = 1; number <= count; number++)
    Episode({'title': '第$number集', 'currentEpisode': number}, number),
];

List<RouteEntry> entriesOf(List<Episode> episodes) {
  final routes = extractDetailRoutes(episodes);
  if (routes.isNotEmpty) {
    return [
      for (final item in routes.first.entries)
        (
          episode: item.episode,
          index: item.index,
          label: compactEpisodeLabel(item.label, item.episode.number),
        ),
    ];
  }
  return [
    for (final (index, episode) in episodes.indexed)
      (
        episode: episode,
        index: index,
        label: compactEpisodeLabel(episode.title, episode.number),
      ),
  ];
}

void expectRendersFully(WidgetTester tester, String label, {int minLines = 1}) {
  final finder = find.text(label);
  expect(finder, findsOneWidget);
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  expect(paragraph.didExceedMaxLines, isFalse);
  expect(paragraph.text.toPlainText(), label);
  expect(paragraph.constraints.hasBoundedWidth, isTrue);
  final painter = TextPainter(
    text: paragraph.text,
    textDirection: TextDirection.ltr,
    textScaler: paragraph.textScaler,
    maxLines: null,
  )..layout(maxWidth: paragraph.constraints.maxWidth);
  expect(painter.computeLineMetrics().length, greaterThanOrEqualTo(minLines));
  expect(paragraph.size.height, greaterThanOrEqualTo(painter.height - 1));
}

Finder cellOf(String label, Type type) =>
    find.ancestor(of: find.text(label), matching: find.byType(type)).first;

void expectSameRow(WidgetTester tester, String left, String right, Type type) {
  final a = tester.getTopLeft(cellOf(left, type));
  final b = tester.getTopLeft(cellOf(right, type));
  expect((a.dy - b.dy).abs(), lessThan(2));
  expect((a.dx - b.dx).abs(), greaterThan(8));
}

void expectStacked(WidgetTester tester, String above, String below, Type type) {
  final a = tester.getTopLeft(cellOf(above, type));
  final b = tester.getTopLeft(cellOf(below, type));
  expect(b.dy, greaterThan(a.dy + 8));
}

void setSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> pumpPlayer(
  WidgetTester tester,
  Size size,
  List<Episode> episodes, {
  double textScale = 1,
}) async {
  setSurface(tester, size);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: EpisodeGrid(
          episodes: episodes,
          current: 0,
          selecting: false,
          selected: const {},
          onSelectionChanged: () {},
          onPick: (_) {},
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> pumpDetailGrid(
  WidgetTester tester,
  Size size,
  List<Episode> episodes,
) async {
  setSurface(tester, size);
  await tester.pumpWidget(
    AppScope(
      repository: FakeRepository(),
      formFactor: FormFactor.window,
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: DetailEpisodeGrid(
              entries: entriesOf(episodes),
              metrics: detailPhoneMetrics,
              currentIndex: null,
              onPick: (_) {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> pumpTelevision(
  WidgetTester tester,
  List<Episode> episodes,
  String until,
) async {
  final item = drama('net', title: '庆余年 第二季', episodes: episodes.length);
  final repository = FakeRepository()
    ..details[item.id] = DramaDetail(item, episodes);
  final store = await openStore();
  final details = DramaDetails(repository, store, item);
  addTearDown(details.dispose);
  setSurface(tester, const Size(1280, 720));
  await tester.pumpWidget(
    AppScope(
      repository: repository,
      formFactor: FormFactor.television,
      child: MaterialApp(
        home: ListenableBuilder(
          listenable: details,
          builder: (context, _) => TelevisionDetail(
            details: details,
            store: store,
            status: const SizedBox.shrink(),
            onResume: () {},
            onEpisode: (_) {},
            onSeason: (_) {},
            onDescription: () {},
          ),
        ),
      ),
    ),
  );
  final finder = find.text(until);
  for (var attempt = 0; attempt < 30; attempt++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('电视详情页没有渲染「$until」');
}

void main() {
  test('网盘原文件名在线路拆分后仍然完整', () {
    expect(compactEpisodeLabel(longName, 1), longName);
    expect(compactEpisodeLabel('第8集', 8), '8');
    expect(
      descriptiveEpisodeName(namedEpisode(1, '夸克网盘 · $longName')),
      longName,
    );
    expect(
      descriptiveEpisodeName(namedEpisode(8, '第8集', netdisk: false)),
      isNull,
    );
    final routes = extractDetailRoutes(longEpisodes);
    expect(routes.single.name, '夸克网盘');
    expect(routes.single.entries.map((entry) => entry.label), [
      longName,
      secondName,
      thirdName,
    ]);
  });

  testWidgets('播放页手机宽度完整换行长文件名，数字选集仍横排', (tester) async {
    await pumpPlayer(tester, const Size(390, 800), longEpisodes);
    expectRendersFully(tester, longName, minLines: 3);
    expectRendersFully(tester, secondName, minLines: 3);
    expectRendersFully(tester, thirdName);
    expectStacked(tester, longName, secondName, InkWell);
    expectStacked(tester, secondName, thirdName, InkWell);

    await pumpPlayer(tester, const Size(390, 800), numericEpisodes(12));
    expect(find.text('1'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expectSameRow(tester, '1', '2', InkWell);
    expectSameRow(tester, '2', '3', InkWell);
    expect(
      tester.getSize(cellOf('1', InkWell)).height,
      inInclusiveRange(40, 64),
    );
  });

  testWidgets('播放页宽屏两列仍完整渲染长文件名', (tester) async {
    await pumpPlayer(tester, const Size(1280, 720), longEpisodes);
    expectRendersFully(tester, longName, minLines: 3);
    expectRendersFully(tester, secondName, minLines: 3);
    expectRendersFully(tester, thirdName);
    expectSameRow(tester, longName, secondName, InkWell);
    expectStacked(tester, longName, thirdName, InkWell);
  });

  testWidgets('播放页大字号也不截断长文件名', (tester) async {
    await pumpPlayer(
      tester,
      const Size(390, 900),
      longEpisodes,
      textScale: 1.6,
    );
    expectRendersFully(tester, longName, minLines: 3);
  });

  testWidgets('详情页手机完整换行长文件名，数字选集仍横排', (tester) async {
    await pumpDetailGrid(tester, const Size(390, 800), longEpisodes);
    expectRendersFully(tester, longName, minLines: 3);
    expectRendersFully(tester, secondName, minLines: 3);
    expectStacked(tester, longName, secondName, InkWell);
    expectStacked(tester, secondName, thirdName, InkWell);

    await pumpDetailGrid(tester, const Size(900, 800), longEpisodes);
    expectRendersFully(tester, longName, minLines: 3);
    expectSameRow(tester, longName, secondName, InkWell);
    expectStacked(tester, longName, thirdName, InkWell);

    await pumpDetailGrid(tester, const Size(390, 800), numericEpisodes(12));
    expect(find.text('1'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expectSameRow(tester, '1', '2', InkWell);
    expectSameRow(tester, '2', '3', InkWell);
    expect(
      tester.getSize(cellOf('1', InkWell)).height,
      inInclusiveRange(40, 70),
    );
  });

  testWidgets('网盘解析文件列表完整换行长文件名', (tester) async {
    setSurface(tester, const Size(390, 800));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              NetdiskFileRow(
                index: 0,
                name: longName,
                sizeLabel: '4.3 GB',
                onTap: () {},
              ),
              NetdiskFileRow(
                index: 1,
                name: secondName,
                sizeLabel: '1.1 GB',
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );
    expectRendersFully(tester, longName, minLines: 3);
    expectRendersFully(tester, secondName, minLines: 3);
    expectStacked(tester, longName, secondName, InkWell);
  });

  testWidgets('播放中的描述性文件名完整换行，数字集仍显示集数', (tester) async {
    setSurface(tester, const Size(390, 800));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlaybackFileLabel(
            episode: namedEpisode(1, '夸克网盘 · $longName'),
            dramaTitle: '庆余年 第二季',
            style: const TextStyle(fontSize: 18, height: 1.35),
          ),
        ),
      ),
    );
    expectRendersFully(tester, '庆余年 第二季 · $longName', minLines: 3);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlaybackFileLabel(
            episode: namedEpisode(4, '第4集', netdisk: false),
            dramaTitle: '剧甲',
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ),
    );
    expect(find.text('剧甲 第 4 集'), findsOneWidget);
  });

  testWidgets('电视播放页选集面板看完全名并用方向键选中', (tester) async {
    setSurface(tester, const Size(1280, 720));
    final picked = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: TelevisionEpisodePanel(
          episodes: longEpisodes,
          current: 0,
          onPick: picked.add,
          onClose: () {},
        ),
      ),
    );
    await tester.pump();
    expectRendersFully(tester, longName, minLines: 3);
    expectRendersFully(tester, secondName, minLines: 3);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(picked, [1]);
  });

  testWidgets('电视详情页完整换行长文件名，数字选集保持多列', (tester) async {
    await pumpTelevision(tester, longEpisodes, longName);
    expectRendersFully(tester, longName, minLines: 3);
    expectRendersFully(tester, secondName, minLines: 3);
    expectRendersFully(tester, thirdName);
    expectSameRow(tester, longName, secondName, GestureDetector);
    expectStacked(tester, longName, thirdName, GestureDetector);

    await pumpTelevision(tester, numericEpisodes(12), '1');
    expect(find.text('1'), findsOneWidget);
    expectSameRow(tester, '1', '2', GestureDetector);
    expectSameRow(tester, '2', '3', GestureDetector);
    expect(
      tester.getSize(cellOf('1', GestureDetector)).height,
      inInclusiveRange(40, 56),
    );
  });
}
