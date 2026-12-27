import fs from 'node:fs';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';

const source = fs.readFileSync('Klimax/TodayView.swift', 'utf8');
const reorderModel = fs.readFileSync('Klimax/WidgetReorder.swift', 'utf8');
const start = source.indexOf('private struct TodayWidgetMetrics {');
const end = source.indexOf('private struct TodayWidgetRowLayout:', start);
assert.ok(start >= 0 && end > start);
const model = source.slice(start, end);
const program = `import Foundation
${model}
let fixtures: [(Double, Double, Double, Double, Double, Double)] = [
 (320,568,141,292,141,311), (375,667,148,321,148,324),
 (375,812,155,329,155,345), (390,844,158,338,158,354),
 (393,852,158,338,158,354), (414,736,159,348,157,357),
 (414,896,169,360,169,379), (428,926,170,364,170,382),
 (430,932,170,364,170,382)
]
for f in fixtures {
 for landscape in [false, true] {
  let screen = CGSize(width: landscape ? f.1 : f.0, height: landscape ? f.0 : f.1)
  let m = TodayWidgetMetrics.resolve(screen: screen, availableWidth: f.0)
  precondition(m.small == f.2 && m.medium == f.3 && m.mediumHeight == f.4 && m.largeHeight == f.5)
  precondition(abs(2 * m.small + m.gap - m.medium) < 0.001)
  for width in [0.0, 200.0, 280.0, 600.0] {
   let scaled = TodayWidgetMetrics.resolve(screen: screen, availableWidth: width)
   precondition(scaled.medium <= width + 0.0001 && scaled.gap >= -0.0001)
   precondition(scaled.largeHeight >= scaled.mediumHeight)
  }
 }
}
print("PASS: 9 Apple iPhone profiles, rotation, constrained widths and large/medium geometry.")
`;
const result = spawnSync('swift', ['-module-cache-path', '/tmp/klimax-interface-greek-module-cache', '-'], {input: program, encoding: 'utf8'});
assert.equal(result.status, 0, result.stderr || result.stdout);
console.log(result.stdout.trim());
for (const token of ['@AppStorage("today.widgetLayout.v3")', 'case wide', 'player.toggle()', 'player.open(homily', 'FastingCalendarView(date: selectedDate)', 'startIndex: selectedIndex', '.allowsHitTesting(!isEditingDashboard)', '.frame(width: geometry.size.width, height: geometry.size.height)']) {
 assert.ok(source.includes(token), token);
}
console.log('PASS: saved-layout compatibility, isolated editing controls and interactive routes remain wired.');
const fasting = source.slice(source.indexOf('private struct FastingDashboardCard'), source.indexOf('private struct TodayWidgetAtmosphere'));
assert.ok(!fasting.includes('level.shortName'), 'Small fasting cards must state the rule, not a vague legend abbreviation.');
assert.ok(!fasting.includes('if size == .large { Spacer'), 'Large fasting cards must not stretch a blank spacer.');
assert.ok(fasting.includes('fastingMonthGrid(selectedDate: selectedDate)'));
assert.ok(fasting.includes('ForEach(0..<cells'), 'The large calendar must include the full month.');
assert.ok(source.includes('.sheet(isPresented: $showWidgetGallery)'), 'The gallery must be a separate modal.');
assert.ok(!source.includes('if isEditingDashboard { return true }'), 'Removed widgets must leave the editing board.');
assert.ok(source.includes('private struct WidgetResizeHandle'));
assert.ok(source.includes('widgets.append(TodayWidgetConfig(id: id, size: size))'));
const titles = fs.readFileSync('Klimax/FastingLevel+UI.swift', 'utf8').split('var widgetTitle: String')[1].split('var widgetTint:')[0];
assert.ok(fasting.includes('level.widgetTitle'));
for (const label of ['Χωρίς νηστεία', 'Χωρίς κρέας', 'Επιτρέπεται ψάρι', 'Λάδι και κρασί', 'Ξηροφαγία']) {
 assert.ok(titles.includes(label), `Missing complete fasting label: ${label}`);
}
console.log('PASS: full-month fasting calendar, popup gallery, removal and corner resize wiring.');
const boardStart = source.indexOf('private struct TodayWidgetBoardLayout: Layout {');
const boardEnd = source.indexOf('    func sizeThatFits(', boardStart);
const board = source.slice(boardStart, boardEnd)
 .replace('private struct TodayWidgetBoardLayout: Layout {', 'struct TodayWidgetBoardLayout {')
 .replaceAll('UIScreen.main.bounds.size', 'CGSize(width: 393, height: 852)') + '\n}';
const previewOrder = source.match(/private func previewOrder\([\s\S]*?\n\}/)?.[0];
assert.ok(previewOrder, 'The editor must map visible positions back to saved widget order.');
const boardProgram = `import Foundation
import CoreGraphics
enum TodayWidgetSize { case small, wide, large }
${model}
${board}
${reorderModel}
struct TodayWidgetConfig { let id: Int }
${previewOrder}
let all = (0..<7).map { TodayWidgetConfig(id: $0) }
let visible = all.filter { $0.id % 2 == 1 }
precondition(previewOrder(all, visible: visible, from: 0, to: 2).map { $0.id } == [0,3,2,5,4,1,6])
precondition(previewOrder(all, visible: visible, from: 2, to: 0).map { $0.id } == [0,5,2,1,4,3,6])
let choices: [TodayWidgetSize] = [.small, .wide, .large]
func layout(_ sizes: [TodayWidgetSize], width: CGFloat = 353) -> [CGRect] {
 TodayWidgetBoardLayout(sizes: sizes, spacing: 20).frames(width: width)
}
func center(_ frame: CGRect) -> CGPoint { CGPoint(x: frame.midX, y: frame.midY) }
func expectMove(_ sizes: [TodayWidgetSize], _ from: Int, _ target: Int, _ point: CGPoint, width: CGFloat = 353) {
 let to = WidgetReorder.destination(from: from, center: point, frames: layout(sizes, width: width))
 precondition(to == target, "Unexpected destination for \\(sizes) from \\(from) at \\(point): \\(to), wanted \\(target)")
 var moved = sizes
 moved.insert(moved.remove(at: from), at: to)
 precondition(WidgetReorder.destination(from: to, center: point, frames: layout(moved, width: width)) == to,
              "A stationary drag must not trigger a second reorder")
}
precondition(WidgetReorder.destination(from: 0, center: .zero, frames: []) == 0)
expectMove([.large], 0, 0, CGPoint(x: 130, y: -120))
for width: CGFloat in [240, 353, 600] {
 for span: TodayWidgetSize in [.wide, .large] {
  let sizes: [TodayWidgetSize] = [.small, .small, span, .small, .small, .wide]
  let rects = layout(sizes, width: width)
  for column in 0...1 {
   precondition(WidgetReorder.dropIndex(from: 2, over: column, frames: rects) == 0)
   precondition(WidgetReorder.dropIndex(from: 2, over: column + 3, frames: rects) == 4)
   precondition(WidgetReorder.dropIndex(from: column, over: 2, frames: rects) == 2)
   precondition(WidgetReorder.dropIndex(from: 0, over: column, frames: rects) == column)
  }
  // Crossing either column, including the empty gutter, moves a whole row.
  for x in [rects[0].midX, width / 2 - 3, width / 2, width / 2 + 3, rects[1].midX] {
   expectMove(sizes, 2, 0, CGPoint(x: x, y: rects[0].midY), width: width)
   expectMove(sizes, 2, 4, CGPoint(x: x, y: rects[3].midY), width: width)
   expectMove(sizes, 2, 5, CGPoint(x: x, y: rects[5].maxY), width: width)
  }
  expectMove(sizes, 5, 0, CGPoint(x: width / 2, y: -50), width: width)
 }
}
let pairs: [TodayWidgetSize] = [.small, .small, .small, .small]
let pairFrames = layout(pairs)
for i in pairFrames.indices {
 for j in pairFrames.indices { expectMove(pairs, i, j, center(pairFrames[j])) }
}
let gutter = (pairFrames[0].midX + pairFrames[1].midX) / 2
expectMove(pairs, 0, 0, CGPoint(x: gutter + 2, y: pairFrames[0].midY))
expectMove(pairs, 1, 1, CGPoint(x: gutter - 2, y: pairFrames[1].midY))
let mixed: [TodayWidgetSize] = [.small, .small, .large, .small, .small]
let rects = layout(mixed)
expectMove(mixed, 1, 2, center(rects[3]))
expectMove(mixed, 0, 3, center(rects[4]))
expectMove(mixed, 4, 0, center(rects[0]))
expectMove(mixed, 3, 1, center(rects[1]))
expectMove(mixed, 0, 2, CGPoint(x: rects[0].midX, y: rects[2].midY + 30))
let orphan: [TodayWidgetSize] = [.small, .wide, .small]
expectMove(orphan, 1, 1, CGPoint(x: gutter, y: layout(orphan)[1].midY + 25))
expectMove(orphan, 1, 2, center(layout(orphan)[2]))
print("PASS: full-width row swaps, gutter stability, column changes, lone smalls and multirow moves.")
var samples = 0
for pattern in 0..<729 {
 var code = pattern
 var sizes: [TodayWidgetSize] = []
 for _ in 0..<6 { sizes.append(choices[code % 3]); code /= 3 }
 let frames = layout(sizes)
 precondition(frames.count == sizes.count)
 for i in frames.indices {
  precondition(frames[i].minX >= 0 && frames[i].maxX <= 353)
  for j in frames.indices where j > i { precondition(!frames[i].intersects(frames[j])) }
  expectMove(sizes, i, i, center(frames[i]))
  for y in stride(from: 0, through: Int(frames.last!.maxY), by: 37) {
   let point = CGPoint(x: y % 348, y: y)
   let j = WidgetReorder.destination(from: i, center: point, frames: frames)
   precondition(frames.indices.contains(j))
   var moved = sizes
   moved.insert(moved.remove(at: i), at: j)
   precondition(WidgetReorder.destination(from: j, center: point, frames: layout(moved)) == j)
   if sizes[i] != .small && i != j {
    var remaining = frames
    remaining.remove(at: i)
    if j > 0 && j < remaining.count {
     precondition(remaining[j - 1].minY != remaining[j].minY, "A full-width widget split a pair")
    }
   }
   samples += 1
  }
 }
}
print("PASS: 729 mixed-size layouts stay in bounds without overlap and", samples, "drag positions stay stable after reflow.")
`;
const boardResult = spawnSync('swift', ['-module-cache-path', '/tmp/klimax-interface-greek-module-cache', '-'], {input: boardProgram, encoding: 'utf8'});
assert.equal(boardResult.status, 0, boardResult.stderr || boardResult.stdout);
console.log(boardResult.stdout.trim());
assert.ok(source.includes('WidgetGalleryPreview(title: id.title'));
assert.ok(source.includes('.updating($swipe)'));
assert.ok(source.includes('switch startingSize ?? size'));
const move = source.slice(source.indexOf('private func moveWidget('), source.indexOf('private func finishWidgetDrag('));
assert.ok(move.includes('WidgetReorder.destination(') && move.includes('widgets = previewOrder('),
          'Reorder visible slots while dragging, without moving the hidden widgets.');
assert.ok(move.includes('lift.frame.midX') && move.includes('lift.frame.midY') && move.includes('.frames(width: widgetBoardWidth)'),
          'Use the lifted center and the current board geometry, independent of the touch point.');
assert.ok(source.includes('if cancelled { widgets = lift.original }') && source.includes('saveWidgets(widgets)'),
          'Cancelled gestures restore the original arrangement.');
console.log('PASS: swipe previews, resize origin, live reordering and hidden widget positions.');
const surface = source.slice(source.indexOf('private struct WidgetBoardDragSurface: UIViewRepresentable'));
assert.ok(surface.includes('UIPanGestureRecognizer') && surface.includes('case .changed: track()') &&
          surface.includes('pan.translation(in: window)') && surface.includes('shift.y + scrolled'),
          'Keep the finger attached to its grab point during edge scrolling.');
const contents = source.slice(source.indexOf('private func widgetContainer('), source.indexOf('private func widgetContainer(') + 2400);
assert.ok(contents.includes('WidgetBoardDragSurface(') && contents.includes('moved: { moveWidget(') &&
          contents.indexOf('WidgetBoardDragSurface(') < contents.indexOf('resizeBadge('),
          'The editing surface must stay above widget links and below resize controls.');
assert.ok(!source.includes('NSLog("WIDGETDRAG'), 'Temporary drag diagnostics must not ship.');
console.log('PASS: board-local drag centers, window-space translation, independent pan surface and clean diagnostics.');
