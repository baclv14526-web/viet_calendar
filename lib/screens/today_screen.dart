import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../models/calendar_event.dart';
import '../services/calendar_bloc.dart';
import '../utils/lunar_converter.dart';
import '../utils/can_chi_helper.dart';
import '../widgets/event_detail_sheet.dart';
import 'add_event_screen.dart';
import 'day_view_screen.dart';

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  late DateTime _now;
  late Timer _timer;
  late String _quote;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    // Mỗi lần mở app chọn ngẫu nhiên 1 câu danh ngôn mới từ kho 1000 câu
    _quote = CanChiHelper.randomQuote();
    // Cập nhật đồng hồ mỗi phút để giờ hoàng đạo realtime
    _timer = Timer.periodic(const Duration(seconds: 60), (_) {
      if (!mounted) return;
      final newNow = DateTime.now();
      final isNewDay = newNow.day != _now.day ||
          newNow.month != _now.month ||
          newNow.year != _now.year;
      setState(() {
        _now = newNow;
        if (isNewDay) {
          _quote = CanChiHelper.randomQuote(exclude: _quote);
        }
      });
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lunar = LunarConverter.solarToLunar(_now);
    final lunarYearName = LunarConverter.getLunarYearName(lunar.year);
    final hoangDao = CanChiHelper.gioHoangDao(_now);
    final isHD = CanChiHelper.isHoangDao(_now);
    final bottomInset = 72 + MediaQuery.paddingOf(context).bottom;
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F0), // Nền kem như tờ lịch
      body: BlocBuilder<CalendarBloc, CalendarState>(
        buildWhen: (p, c) => p.events != c.events,
        builder: (context, state) {
          final key = DateTime(_now.year, _now.month, _now.day);
          final events = state.events[key] ?? [];

          if (events.isEmpty) {
            return Column(
              children: [
                // ── Header tháng dương & âm ──────────────────────────────
                _buildHeader(context, theme, topInset, lunar, lunarYearName),

                // ── Thân tờ lịch co giãn tự động sát mép menu ────────────
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(8, 4, 8, bottomInset),
                    child: _buildCalendarBody(
                        context, theme, lunar, hoangDao, isHD, events),
                  ),
                ),
              ],
            );
          }

          // Khi có sự kiện hôm nay: cuộn mượt mà và hiển thị danh sách sự kiện
          final screenH = MediaQuery.sizeOf(context).height;
          final calendarCardH = (screenH - topInset - bottomInset - 80)
              .clamp(380.0, 520.0);

          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.only(bottom: bottomInset + 8),
            child: Column(
              children: [
                _buildHeader(context, theme, topInset, lunar, lunarYearName),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: SizedBox(
                    height: calendarCardH,
                    child: _buildCalendarBody(
                        context, theme, lunar, hoangDao, isHD, events),
                  ),
                ),
                _buildTodayEvents(context, theme, events),
              ],
            ),
          );
        },
      ),
      floatingActionButton: Padding(
        padding: EdgeInsets.only(bottom: bottomInset - 64),
        child: FloatingActionButton(
          onPressed: () => _addEvent(context),
          backgroundColor: theme.colorScheme.primary,
          foregroundColor: Colors.white,
          mini: false,
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  // ─── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader(
    BuildContext context,
    ThemeData theme,
    double topInset,
    dynamic lunar,
    String lunarYearName,
  ) {
    return Container(
      color: theme.colorScheme.primary,
      padding: EdgeInsets.fromLTRB(16, topInset + 8, 16, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Dương lịch
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('MMMM yyyy', 'vi_VN').format(_now),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Ngày ${CanChiHelper.dayOfYear(_now)}  •  Tuần ${CanChiHelper.weekOfYear(_now)}',
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
          // Âm lịch (Hán tự phong cách)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                CanChiHelper.thangHanSimple[lunar.month - 1],
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'serif',
                ),
              ),
              Text(
                lunarYearName,
                style: const TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── Calendar body (tờ lịch chính) ─────────────────────────────────────────

  Widget _buildCalendarBody(
    BuildContext context,
    ThemeData theme,
    dynamic lunar,
    List<String> hoangDao,
    bool isHD,
    List<CalendarEvent> events,
  ) {
    final screenW = MediaQuery.sizeOf(context).width;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // ── Hoàng đạo / Hắc đạo badge + Ngày/Tuần trong năm ──────
          _buildTopBadge(theme, isHD, events.length),

          // ── Số ngày lớn (dương lịch) ──────────────────────────────
          GestureDetector(
            onTap: () => _openDayView(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                '${_now.day}',
                style: TextStyle(
                  fontSize: screenW * 0.36,
                  fontWeight: FontWeight.w900,
                  color: _dayNumberColor(),
                  height: 1.0,
                  letterSpacing: -4,
                ),
              ),
            ),
          ),

          // ── Câu danh ngôn ─────────────────────────────────────────
          GestureDetector(
            onTap: () => setState(() {
              _quote = CanChiHelper.randomQuote(exclude: _quote);
            }),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _quote,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: Colors.grey[600],
                  fontStyle: FontStyle.italic,
                  height: 1.3,
                ),
              ),
            ),
          ),

          const SizedBox(height: 4),

          // ── Giờ hoàng đạo ─────────────────────────────────────────
          _buildHoangDaoRow(theme, hoangDao),

          const Divider(height: 1, thickness: 0.5),

          // ── Thứ hàng dưới ─────────────────────────────────────────
          _buildWeekdayRow(theme),

          const Divider(height: 1, thickness: 0.5),

          // ── Can Chi + Âm lịch (Co giãn tự động lấp đầy nền vàng) ──
          Expanded(
            child: _buildBottomInfo(context, theme, lunar),
          ),
        ],
      ),
    );
  }

  // Badge hoàng đạo / hắc đạo + Sự kiện hôm nay
  Widget _buildTopBadge(ThemeData theme, bool isHD, int eventCount) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Hoàng đạo / Hắc đạo
          Row(
            children: [
              Icon(
                isHD ? Icons.star : Icons.star_border,
                size: 14,
                color: isHD ? const Color(0xFFFFAB00) : Colors.grey,
              ),
              const SizedBox(width: 4),
              Text(
                isHD ? 'hoàng đạo' : 'hắc đạo',
                style: TextStyle(
                  fontSize: 12,
                  color: isHD
                      ? const Color(0xFFFFAB00)
                      : Colors.grey[400],
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (eventCount > 0) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.event_note,
                          size: 11, color: theme.colorScheme.primary),
                      const SizedBox(width: 3),
                      Text(
                        '$eventCount sự kiện',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          // Ngày / Tuần
          Text(
            'NGÀY ${CanChiHelper.dayOfYear(_now)}  •  TUẦN ${CanChiHelper.weekOfYear(_now)}',
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey[500],
              letterSpacing: 0.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Color _dayNumberColor() {
    if (_now.weekday == DateTime.sunday) return const Color(0xFFD32F2F);
    if (_now.weekday == DateTime.saturday) return const Color(0xFFF57C00);
    return const Color(0xFF212121);
  }

  // Hàng giờ hoàng đạo
  Widget _buildHoangDaoRow(ThemeData theme, List<String> hoangDao) {
    final currentChi = CanChiHelper.diaChi[
        (((_now.hour + 1) ~/ 2)) % 12];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      child: Column(
        children: [
          Text(
            'Giờ hoàng đạo:',
            style: TextStyle(
              fontSize: 10,
              color: Colors.grey[500],
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: hoangDao.map((chi) {
              final isCurrent = chi == currentChi;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                decoration: BoxDecoration(
                  color: isCurrent
                      ? const Color(0xFFFFAB00)
                      : const Color(0xFFFFF8E1),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: isCurrent
                        ? const Color(0xFFFFAB00)
                        : const Color(0xFFFFE082),
                    width: isCurrent ? 1.5 : 1,
                  ),
                ),
                child: Text(
                  chi,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: isCurrent ? Colors.white : const Color(0xFF795548),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Color _weekdayBannerColor() {
    if (_now.weekday == DateTime.sunday) return const Color(0xFFD32F2F);
    if (_now.weekday == DateTime.saturday) return const Color(0xFFF57C00);
    return const Color(0xFF5A6D9D);
  }

  // Hàng thứ trong tuần (3 ngôn ngữ)
  Widget _buildWeekdayRow(ThemeData theme) {
    final thu = DateFormat('EEEE', 'vi_VN').format(_now).toUpperCase();
    final thuHan = CanChiHelper.thuTrongTuanHan(_now);

    return Container(
      color: _weekdayBannerColor(),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          // Thứ tiếng Anh
          Text(
            _thuViet(_now.weekday),
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withOpacity(0.85),
              fontWeight: FontWeight.w500,
            ),
          ),
          // Thứ viết đầy đủ
          Text(
            thu,
            style: const TextStyle(
              fontSize: 16,
              color: Colors.white,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
          // Thứ tiếng Hán
          Text(
            thuHan,
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withOpacity(0.85),
              fontFamily: 'serif',
            ),
          ),
        ],
      ),
    );
  }

  String _thuViet(int weekday) {
    const map = {
      1: 'Monday', 2: 'Tuesday', 3: 'Wednesday',
      4: 'Thursday', 5: 'Friday', 6: 'Saturday', 7: 'Sunday',
    };
    return map[weekday] ?? '';
  }

  // Phần dưới: Can Chi (trái) + Âm lịch (giữa) + Hán tự (phải) co giãn lấp đầy nền vàng
  Widget _buildBottomInfo(BuildContext context, ThemeData theme, dynamic lunar) {
    final ngayCC = CanChiHelper.ngayCanChi(_now);
    final thangCC = CanChiHelper.thangCanChi(lunar.month, lunar.year);
    final namCC = CanChiHelper.namCanChi(lunar.year);
    final gioCC = CanChiHelper.currentGioCanChi(_now);
    final ngayHan = CanChiHelper.ngayHan(lunar.day);
    final namHan = CanChiHelper.namCanChiHan(lunar.year);
    final thangHan = CanChiHelper.thangHanSimple[lunar.month - 1];
    final ngayCCHan = CanChiHelper.ngayCanChiHan(_now);

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFFF3E0),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
      ),
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // ── Cột trái: Can Chi ──────────────────────────────────
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _canChiItem('Giờ $gioCC'),
                  _canChiItem('Ngày $ngayCC'),
                  _canChiItem('Tháng $thangCC'),
                  _canChiItem('Năm $namCC'),
                ],
              ),
            ),

            // ── Cột giữa: Âm lịch lớn ─────────────────────────────
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Tháng ${lunar.month}${lunar.isLeapMonth ? " nhuận" : ""}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.brown[600],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: Colors.brown.withOpacity(0.25),
                              width: 0.8,
                            ),
                            bottom: BorderSide(
                              color: Colors.brown.withOpacity(0.25),
                              width: 0.8,
                            ),
                          ),
                        ),
                        child: Text(
                          'ÂM LỊCH',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Colors.brown[500],
                            letterSpacing: 2.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${lunar.day}',
                    style: TextStyle(
                      fontSize: 56,
                      fontWeight: FontWeight.w900,
                      color: Colors.brown[700],
                      height: 1.0,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _openDayView(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Xem chi tiết',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Cột phải: Hán tự ──────────────────────────────────
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _hanItem(namHan),
                  _hanItem(thangHan),
                  Text(
                    ngayHan,
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF5D4037),
                      fontFamily: 'serif',
                      height: 1.1,
                    ),
                  ),
                  _hanItem(ngayCCHan),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _canChiItem(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(
          text,
          style: const TextStyle(fontSize: 11, color: Color(0xFF5D4037)),
        ),
      );

  Widget _hanItem(String text) => Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: Color(0xFF5D4037),
          fontFamily: 'serif',
        ),
        textAlign: TextAlign.right,
      );

  // ─── Sự kiện hôm nay ────────────────────────────────────────────────────────

  Widget _buildTodayEvents(
    BuildContext context,
    ThemeData theme,
    List<CalendarEvent> events,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              children: [
                Icon(Icons.event, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Sự kiện hôm nay (${events.length})',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 0.5),
          ...events.map((e) => _eventTile(context, e)),
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _eventTile(BuildContext context, CalendarEvent event) {
    final isHoliday = event.type == EventType.holiday ||
        event.type == EventType.lunarHoliday;

    return InkWell(
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) => EventDetailSheet(event: event),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 36,
              decoration: BoxDecoration(
                color: event.color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (!event.isAllDay && event.startTime != null)
                    Text(
                      event.startTime!.format(context),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey[600],
                      ),
                    )
                  else
                    Text(
                      isHoliday ? 'Ngày lễ' : 'Cả ngày',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey[600],
                      ),
                    ),
                ],
              ),
            ),
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: event.color,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Actions ────────────────────────────────────────────────────────────────

  void _openDayView(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: context.read<CalendarBloc>(),
          child: DayViewScreen(initialDate: _now),
        ),
      ),
    );
  }

  void _addEvent(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: context.read<CalendarBloc>(),
          child: AddEventScreen(initialDate: _now),
        ),
      ),
    ).then((_) {
      if (!mounted) return;
      // Sử dụng DateTime.now() hiện tại thay vì _now đã cũ
      final currentDate = DateTime.now();
      setState(() => _now = currentDate);
      context.read<CalendarBloc>().add(LoadCalendarEvents(currentDate));
    });
  }
}
