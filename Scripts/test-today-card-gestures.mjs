import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
const source = readFileSync('Klimax/TodayView.swift', 'utf8');
const swipe = source.slice(source.indexOf('private struct SwipeDeleteContainer'), source.indexOf('private struct PlannerHorizontalSwipe'));
assert(swipe.indexOf('content\n') < swipe.indexOf('Button(role: .destructive)'));
assert(swipe.indexOf('.contentShape(Rectangle())') < swipe.indexOf('.offset(x:'));
assert(swipe.includes('.zIndex(1)'));
assert(swipe.includes('revealed = (revealed ? -74 : 0) + translation < -44'));
assert(swipe.includes('.accessibilityAction(named: Text("Διαγραφή από την ημέρα"))'));
const planner = source.slice(source.indexOf('private func journeyPlanRow('), source.indexOf('private func archivedGoalRow('));
const active = planner.slice(planner.indexOf('SwipeDeleteContainer'));
assert(planner.includes('if let goal, goal.isArchived') && planner.indexOf('archivedGoalRow(') < planner.indexOf('SwipeDeleteContainer'),
       'Archived records stay outside the editable swipe and drag container');
assert(/journeyLinkedGoalRow\(item,\s*goal:\s*goal\)\s*\.onDrag/.test(active),
       'Drag applies to the whole active goal card');
assert(!/journeyPersonalRow|promotingDayItem|Στόχοι & εργασίες/.test(source),
       'Today must not expose legacy tasks or offer to promote them');
const addMenu = source.slice(source.indexOf('private enum DayEntryRoute:'), source.indexOf('private func menuRow(_ route: DayEntryRoute'));
const addRoutes = [...addMenu.matchAll(/menuRow\(\.(\w+),\s*icon:/g)].map(match => match[1]);
assert.deepEqual(addRoutes, ['goal', 'existing'], 'The add menu offers new goals and existing goals only');
assert(active.includes('.onDrop(') && active.includes('DayPlanDropDelegate('));
const handleStart = source.indexOf('private func journeyDragHandle');
const handle = source.slice(handleStart, source.indexOf('\n    }', handleStart));
assert(handleStart >= 0 && !handle.includes('.onDrag'));
const board = source.slice(source.indexOf('private var widgetBoard:'), source.indexOf('private func removeBadge'));
assert(board.includes('.onDrag') && board.includes('WidgetDropDelegate('));
assert(board.includes('WidgetBoardDragSurface(') && board.includes('WidgetReorder.destination('));
assert(board.includes('WidgetLiftEffect(') && board.indexOf('} else {') < board.indexOf('.onDrag'),
       'The editor must track the current touch independently of the standard long-press drag.');
assert(source.includes('.contextMenu'));
const pager = source.slice(source.indexOf('private var todayPagerBody:'), source.indexOf('private var dashboardPage:'));
assert(source.includes('@State private var todayPage: TodayPage? = .widgets'));
assert(pager.includes('ScrollView(.horizontal)') && pager.includes('.scrollTargetBehavior(.paging)'));
assert(pager.includes('.scrollPosition(id: $todayPage, anchor: .center)'));
assert(pager.indexOf('.id(TodayPage.widgets)') >= 0 && pager.indexOf('.id(TodayPage.widgets)') < pager.indexOf('.id(TodayPage.planner)'));
assert(source.includes('TodayPageTabs(') && source.includes('Button { select(section) }'));
assert(source.includes('self == .widgets ? "Widgets" : "Στόχοι"'), 'The Today tabs are Widgets and Στόχοι');
assert(swipe.includes('allowLeft: true, allowRight: revealed'), 'Right swipes on a closed goal must go back to Widgets');
assert(swipe.includes('beforeY: shortcutTop') && source.includes('shouldReceive touch: UITouch')
       && source.includes('to: .local).y < beforeY'), 'The row must reject player touches before swipe-to-delete can begin');
const player = source.slice(source.indexOf('private struct PlannerAudioRow:'), source.indexOf('extension GoalSource {', source.indexOf('private struct PlannerAudioRow:')));
assert(player.includes('.plannerShortcutArea()') && player.includes('show(1 - page)') && player.includes('allowLeft: true, allowRight: true'),
       'The two audio pages can be switched with either swipe direction');
assert(source.includes('allowLeft: page == 0 && lastListened != nil'), 'An empty audio carousel must yield to the Today pager');
assert(source.includes('allowLeft: selectedIndex + 1 < stories.count'), 'Last story yields to the Today pager');
console.log('PASS: widgets first, two tappable pages, paging, directional goal and widget swipe routing');
console.log('PASS: delete hit-test ordering, open-row swipe state, whole-card planner/widget drag sources, menus retained');
