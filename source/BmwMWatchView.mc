import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Analog chronograph watchface in BMW M Motorsport colours. All colours,
// spacing constants and font roles come from the Theme module.
class BmwMWatchView extends WatchUi.WatchFace {

    private var _error as String or Null = null;      // the last error caught while drawing or touching
    private var _errorUntil as Number = 0;            // System.getTimer() until which it is shown

    private var _cards as Cards = new Cards();
    private var _snap as Snapshot = new Snapshot();   // what the dial shows from the watch, refreshed before drawing
    private var _content as CardContent or Null = null;   // the card showing, as read from the watch
    private var _low as Boolean = false;              // this draw is the watch's low-power (always-on) draw
    private var _card as Symbol or Null = null;       // the quick card showing, if any
    private var _cardAt as Number = 0;                // System.getTimer() when the card went up
    private var _lastTouch as Number = -1000;        // System.getTimer() of the last counted touch
    private var _w as Number = 0;
    private var _h as Number = 0;
    private var _r as Number = 0;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        Fonts.load();
        // one console line: whether the vector fonts loaded, and the real line heights
        System.println("FONTS vector=" + Fonts.vector
            + " label=" + dc.getFontHeight(Fonts.label)
            + " value=" + dc.getFontHeight(Fonts.value)
            + " title=" + dc.getFontHeight(Fonts.title)
            + " | system xtiny=" + dc.getFontHeight(Graphics.FONT_XTINY)
            + " tiny=" + dc.getFontHeight(Graphics.FONT_TINY)
            + " screen=" + dc.getWidth() + "x" + dc.getHeight());
    }

    // Whether the face is drawn in low power is asked of the watch at each draw (System.getDisplayMode),
    // not remembered from onEnterSleep / onExitSleep: those calls can be missed, which once left the
    // face stuck dim on an awake screen. With Always-On Display off the watch turns the screen off
    // and never asks for a low-power draw, so the dimmed look only ever appears when always-on is
    // active. These two just drop a card when the watch dims.
    private function lowPowerMode() as Boolean {
        return (System has :getDisplayMode) && System.getDisplayMode() == System.DISPLAY_MODE_LOW_POWER;
    }

    // A colour as drawn now: in the low-power draw the same colour, dimmed (see Theme.lowPower).
    private function tone(color as Number) as Number {
        return _low ? Theme.lowPower(color) : color;
    }

    function onEnterSleep() as Void {
        _card = null;
        _content = null;
    }

    function onExitSleep() as Void {
        WatchUi.requestUpdate();
    }

    // Drawing and touch handling are wrapped so that an error shows up as text on the face instead
    // of a silent crash back to the default face (the watch's crash log is easy to miss). If the
    // face shows "ERROR", the message below it says what failed; send it along.
    function onUpdate(dc as Dc) as Void {
        try {
            if (_error != null && System.getTimer() < _errorUntil) {
                drawError(dc);
                return;
            }
            prepare();                        // cheap decisions only, before the draw
            drawFace(dc);                     // paints from what is already held: paints at once
            refreshData();                    // then read the watch, for the next draw
        } catch (ex) {
            _error = errorText(ex);
            _errorUntil = System.getTimer() + 10000;
            System.println("ERROR in onUpdate: " + _error);
            drawError(dc);
        }
    }

    // Decisions that need no reading of the watch's data, made before the draw: whether this is the
    // low-power draw, and whether the card has expired.
    private function prepare() as Void {
        _low = lowPowerMode();
        // A watch face may not use Timer (Garmin refuses it: "Symbol 'start' not available to
        // 'Watch Face'"), so the card expires here instead. The watch redraws every second while the
        // screen is awake, and there is no card in the always-on look.
        if (_low || (_card != null && System.getTimer() - _cardAt >= Theme.CARD_MS)) {
            _card = null;
            _content = null;
        }
    }

    // Read the watch AFTER the draw, for the next one. The draw has already painted from the values
    // held from last time, which is invisible for slow-moving figures (steps, battery) and means the
    // first frame after waking is not held up by a read. In the low-power draw this does nothing
    // slow: the snapshot is only loaded if it never was, and without the history read.
    private function refreshData() as Void {
        if (blackFrame()) {
            return;                           // nothing is drawn, so nothing to read
        }
        _snap.refresh(!_low);
        if (_card != null) {
            _content = _cards.build(_card);   // rebuilt each update, so live values (heart rate) move
        }
    }

    private function errorText(ex as Lang.Exception) as String {
        var m = ex.getErrorMessage();
        return (m != null) ? m : "unknown error";
    }

    // The error message, in plain white on black, wrapped to fit.
    private function drawError(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(Theme.WHITE, Theme.BLACK);
        dc.clear();
        dc.setColor(Theme.RED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h / 2 - 80, Fonts.title, "ERROR",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Theme.WHITE, Graphics.COLOR_TRANSPARENT);
        var msg = (_error != null) ? _error : "";
        var perLine = 24;
        var y = h / 2 - 40;
        for (var i = 0; i < 6 && msg.length() > 0; i++) {
            var n = msg.length() < perLine ? msg.length() : perLine;
            dc.drawText(w / 2, y, Fonts.label, msg.substring(0, n),
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            msg = msg.substring(n, msg.length());
            y += 28;
        }
    }

    // True for the watch's low-power frame when the wearer has not said Always-On Display is on: the
    // frame is black, so the screen looks off at once and the draw costs nothing.
    private function blackFrame() as Boolean {
        return _low && !Prefs.alwaysOn();
    }

    private function drawFace(dc as Dc) as Void {
        if (blackFrame()) {
            dc.setColor(Theme.BLACK, Theme.BLACK);
            dc.clear();
            return;
        }
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;
        var r = (w < h ? w : h) / 2 - 4;
        _w = w;
        _h = h;
        _r = r;
        dc.setColor(Theme.WHITE, Theme.BLACK);
        dc.clear();

        drawBezel(dc, cx, cy, r);
        drawMMark(dc, cx, Geometry.badgeCenterY(cy, r), r);
        var info = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        drawWindow(dc, cx + Geometry.middleRingR(r) + Theme.WINDOW_DATE_DX, cy, info.day_of_week.toString().toUpper(), info.day.toString());
        drawBatteryIcon(dc, cx - Geometry.middleRingR(r), cy);

        drawHands(dc, cx, cy, r);

        if (_content != null) {
            _cards.draw(dc, _content);        // the quick card over the dial (only a touch makes one)
        }
    }

    // ---- dial -----------------------------------------------------------

    // ---- touch --------------------------------------------------------------

    // A touch on a zone shows its card; a touch anywhere dismisses a card that is up. The date is
    // the way to the weather: touching it shows the weather card (there is no temperature on the
    // dial). A watch face is documented to receive only a press (touch and hold: WatchFaceDelegate
    // has no tap), and the simulator sends nothing else, so a hold is what works; a device that
    // also sends a tap gets the same behaviour. Returns true if the touch was used.
    function handleTouch(x as Number, y as Number) as Boolean {
        if (lowPowerMode()) {
            return false;       // always-on look: leave the touch to the watch, so it can wake the screen
        }
        try {
            return touch(x, y);
        } catch (ex) {
            _error = errorText(ex);
            _errorUntil = System.getTimer() + 10000;
            System.println("ERROR in handleTouch: " + _error);
            WatchUi.requestUpdate();
            return true;
        }
    }

    private function touch(x as Number, y as Number) as Boolean {
        // One touch can be reported twice (as a tap and as a press): count it once.
        var now = System.getTimer();
        if (now - _lastTouch < 400) {
            return true;
        }
        _lastTouch = now;

        if (_card != null) {
            closeCard();
            return true;
        }
        var hit = Geometry.hitTest(x, y, _w, _h, _r);
        if (hit == null) {
            return false;
        }
        showCard(hit == :date ? :weather : hit);
        return true;
    }

    private function showCard(kind as Symbol) as Void {
        _card = kind;
        _cardAt = System.getTimer();
        _content = _cards.build(kind);    // read the watch now, in the touch, not in the draw
        WatchUi.requestUpdate();
    }

    function closeCard() as Void {
        _card = null;
        _content = null;
        WatchUi.requestUpdate();
    }

    private function rad(deg as Numeric) as Float {
        return deg * Math.PI / 180.0;
    }

    // Three M-colour activity rings inside the lower half of the dial. Each ring is a dim
    // track in a dark tint of the colour that fills to the bright colour.
    //   outer light blue = steps, middle dark blue = active minutes,
    //   inner red        = body battery
    private function drawBezel(dc as Dc, cx as Numeric, cy as Numeric, r as Numeric) as Void {
        // Ring bars are as wide as the M badge stripes, with the same 2 px gap
        // between bars and between the outer ring and the major ticks.
        var w = Geometry.ringWidth(r);
        var pitch = w + Theme.GAP;
        var ringR = Geometry.ringOuterR(r);
        drawRing(dc, cx, cy, ringR,             w, _snap.stepsFrac, Theme.metricColor(:steps));
        drawRing(dc, cx, cy, ringR - pitch,     w, _snap.activeFrac, Theme.metricColor(:active));
        drawRing(dc, cx, cy, ringR - 2 * pitch, w, _snap.bodyFrac, Theme.metricColor(:body));

        // minute / hour ticks
        for (var i = 0; i < 60; i++) {
            var a = rad(i * 6);
            var major = (i % 5 == 0);
            var outer = r - Theme.TICK_INSET;
            var inner = outer - (major ? r * Theme.TICK_MAJOR : r * Theme.TICK_MINOR);
            dc.setPenWidth(major ? 4 : 2);
            dc.setColor(major ? Theme.WHITE : Theme.GREY, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(
                cx + Math.sin(a) * inner, cy - Math.cos(a) * inner,
                cx + Math.sin(a) * outer, cy - Math.cos(a) * outer);
        }
        dc.setPenWidth(1);
    }

    // The track is a 60 degree wedge centred on 6 o'clock. Its ends are straight
    // lines out from the roundel centre at 30 degrees either side of straight
    // down (240 and 300), the same lean as the M badge stripes, and they point at
    // the 7 and 5 o'clock ticks. The fill runs left to right from the 240 end.
    private function drawRing(dc as Dc, cx as Numeric, cy as Numeric, R as Numeric, pen as Number,
                              frac as Float, color as Number) as Void {
        dc.setPenWidth(pen);
        dc.setColor(Theme.dimOf(color), Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, R, Graphics.ARC_COUNTER_CLOCKWISE, 240, 300);
        var span = Geometry.fillDegrees(frac);      // whole degrees, at least 1 for any progress
        if (span > 0) {
            dc.setColor(tone(color), Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, cy, R, Graphics.ARC_COUNTER_CLOCKWISE, 240, 240 + span);
        }
        dc.setPenWidth(1);
    }

    // M badge, traced from the flat logo. Coordinates are in logo units:
    // the badge is 99 units tall and spans x = 9..290. Stripes and M share one
    // slant on the left; the M has a vertical right edge, a top valley with a
    // vertical left side, and two right-angled notches along the bottom.
    // Stripes are 36 wide with an even 5 unit gap, and the M's left edge runs
    // parallel to them, so every gap is the same top to bottom.
    // (Stylised redraw, not the registered logo artwork.)
    private function drawMMark(dc as Dc, cx as Numeric, cy as Numeric, r as Numeric) as Void {
        var mh = r * 0.2;                   // badge height in pixels
        var k = mh / 99.0;                  // pixels per logo unit
        var left = cx - (281 * k) / 2;      // logo is 281 units wide
        var top = cy - mh / 2;

        var colors = [Theme.BLUE, Theme.NAVY, Theme.RED];
        for (var i = 0; i < 3; i++) {
            dc.setColor(tone(colors[i]), Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(Logo.stripePoints(i, left, top, k));     // shared with the page header
        }

        var m = [[132, 99], [189, 0], [227.5, 0], [227.5, 40], [252, 0], [290, 0], [290, 99],
                 [254.5, 99], [254.5, 58], [229.5, 99], [196.5, 99], [196.5, 58], [171.5, 99]];
        dc.setColor(Theme.WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(logoPoints(m, left, top, k));
    }

    private function logoPoints(pts as Array<Array<Numeric> >, left as Numeric, top as Numeric,
                                k as Numeric) as Array<[Numeric, Numeric]> {
        var out = [] as Array<[Numeric, Numeric]>;
        for (var i = 0; i < pts.size(); i++) {
            out.add([left + (pts[i][0] - 9) * k, top + pts[i][1] * k]);
        }
        return out;
    }

    // Roundel at the hand pivot, ringed by the M-colour arcs of the 50 Years
    // emblem. Drawn over the hands' bases. (Stylised redraw.)
    private function drawRoundel(dc as Dc, cx as Numeric, cy as Numeric, r as Numeric) as Void {
        var R = r * 0.11;
        var ri = R * 0.72;

        dc.setPenWidth(5);
        dc.setColor(tone(Theme.BLUE), Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, R + 6, Graphics.ARC_COUNTER_CLOCKWISE, 100, 170);
        dc.setColor(tone(Theme.NAVY), Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, R + 6, Graphics.ARC_COUNTER_CLOCKWISE, 10, 80);
        dc.drawArc(cx, cy, R + 6, Graphics.ARC_COUNTER_CLOCKWISE, 280, 350);
        dc.setColor(tone(Theme.RED), Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, R + 6, Graphics.ARC_COUNTER_CLOCKWISE, 190, 260);
        dc.setPenWidth(1);

        dc.setColor(Theme.BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, R);
        dc.setColor(Theme.WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, ri);
        dc.setColor(tone(Theme.BLUE), Graphics.COLOR_TRANSPARENT);
        fillSector(dc, cx, cy, ri, 90, 180);
        fillSector(dc, cx, cy, ri, 270, 360);
    }

    private function fillSector(dc as Dc, cx as Numeric, cy as Numeric, rr as Numeric,
                                a0 as Numeric, a1 as Numeric) as Void {
        var pts = [[cx, cy]] as Array<[Numeric, Numeric]>;
        var steps = 8;
        for (var i = 0; i <= steps; i++) {
            var a = rad(a0 + (a1 - a0) * i / steps.toFloat());
            pts.add([cx + Math.cos(a) * rr, cy - Math.sin(a) * rr]);
        }
        dc.fillPolygon(pts);
    }

    // The watch battery icon at 9 o'clock, centred on x (see BatteryIcon). The exact figure is on
    // the quick card.
    private function drawBatteryIcon(dc as Dc, x as Numeric, y as Numeric) as Void {
        BatteryIcon.draw(dc, x - Theme.BATT_W / 2, y, _snap.battery, tone(Theme.RED));
    }

    private function drawWindow(dc as Dc, x as Numeric, y as Numeric, label as String, value as String) as Void {
        // The two lines are stacked from their real heights and centred on y.
        var hl = dc.getFontHeight(Fonts.label);
        var hv = dc.getFontHeight(Fonts.value);
        var top = y - (hl + hv) / 2;
        dc.setColor(Theme.GREY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, top + hl / 2, Fonts.label, label,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(Theme.WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, top + hl + hv / 2, Fonts.value, value,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // ---- hands ----------------------------------------------------------

    private function drawHands(dc as Dc, cx as Numeric, cy as Numeric, r as Numeric) as Void {
        var t = System.getClockTime();
        var hourDeg = ((t.hour % 12) + t.min / 60.0) * 30.0;
        var minDeg = (t.min + t.sec / 60.0) * 6.0;

        drawHand(dc, cx, cy, hourDeg, r * 0.56, r * 0.07, r * 0.1, Theme.WHITE, tone(Theme.BLUE));
        drawHand(dc, cx, cy, minDeg, r * 0.88, r * 0.05, r * 0.12, Theme.WHITE, tone(Theme.BLUE));

        if (!_low) {                          // the second hand is the only thing the low-power draw drops
            var a = rad(t.sec * 6.0);
            var tail = r * 0.18;
            var len = r * 0.94;
            dc.setPenWidth(3);
            dc.setColor(Theme.RED, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(
                cx - Math.sin(a) * tail, cy + Math.cos(a) * tail,
                cx + Math.sin(a) * len, cy - Math.cos(a) * len);
            dc.setPenWidth(1);
        }

        drawRoundel(dc, cx, cy, r);
    }

    // Sword-style hand with a lume stripe, rotated by deg clockwise from 12.
    private function drawHand(dc as Dc, cx as Numeric, cy as Numeric, deg as Float,
                              len as Numeric, wid as Numeric, tail as Numeric,
                              body as Number, lume as Number) as Void {
        var a = rad(deg);
        dc.setColor(body, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(handPoints(cx, cy, a, len, wid / 2, tail));
        dc.setColor(lume, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(handPoints(cx, cy, a, len * 0.92, wid / 5, -len * 0.18));
    }

    private function handPoints(cx as Numeric, cy as Numeric, a as Float, len as Numeric,
                                hw as Numeric, tail as Numeric) as Array<[Numeric, Numeric]> {
        var local = [[-hw, -tail], [-hw * 0.6, len], [hw * 0.6, len], [hw, -tail]];
        var out = [] as Array<[Numeric, Numeric]>;
        var s = Math.sin(a);
        var c = Math.cos(a);
        for (var i = 0; i < local.size(); i++) {
            var lx = local[i][0];
            var ly = local[i][1];
            out.add([cx + lx * c + ly * s, cy + lx * s - ly * c]);
        }
        return out;
    }

    // ---- data -----------------------------------------------------------
}
