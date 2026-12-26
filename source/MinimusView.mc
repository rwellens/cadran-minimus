import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;
import Toybox.Weather;

// Kawaii take on the Arc solaire face, same data and logic.
// Layout is designed on a 454 px grid and scaled to the real screen (416 px on both watches).
// Bitmaps are already sized for the 416 px screen.
class MinimusView extends WatchUi.WatchFace {

    // Active palette
    private const BG = 0x0E0C22;
    private const CREAM = 0xFCEFCF;
    private const LABEL = 0xE4E1BE;
    private const DIVIDER = 0x5B4B9A;
    private const GREEN = 0x76AF55;
    private const INK = 0x4A3426;
    private const DOTS = [0xF8C22E, 0xF0705A, 0x3FB8A8, 0x8B5CF6];
    private const NIGHT_DOTS = [0xB7A6E2, 0x8B7BD8, 0xC9B8E8];
    private const LILAC = 0xC9B8E8;
    private const STAR = 0xF7E7A1;
    // Night sky: fixed stars around the arc, clear of the texts ([x, y, radius] on the 454 grid).
    private const STARS = [[139, 28, 3], [168, 60, 4], [214, 54, 3], [262, 56, 4], [300, 20, 3]];

    // Sun arc: dotted, from sunrise (left) to sunset (right), on the 454 grid.
    private const ARC_R = 196;
    private const ARC_FROM = 124;
    private const ARC_TO = 56;
    private const DOT_STEP = 4;

    // Vertical layout of the active face, on the 454 px grid.
    private const SUN_ICON_Y = 79;
    private const SUN_TEXT_Y = 106;
    private const SUN_X = 98;
    private const HR_Y = 86;
    private const DATE_Y = 128;
    private const TIME_Y = 190;
    private const METRIC_ICON_Y = 252;
    private const METRIC_VALUE_Y = 281;
    private const METRIC_LABEL_Y = 304;
    private const COLUMN_DX = 120;
    private const ROBOT_TOP = 312;
    private const SIGN_CENTER_Y_RATIO = 0.885;

    private const DAYS = ["DIMANCHE", "LUNDI", "MARDI", "MERCREDI", "JEUDI", "VENDREDI", "SAMEDI"];
    private const MONTHS = ["JANV", "FÉVR", "MARS", "AVR", "MAI", "JUIN", "JUIL", "AOÛT", "SEPT", "OCT", "NOV", "DÉC"];

    private var _s = 1.0;
    private var _cx = 227;
    private var _cy = 227;
    private var _sleeping = false;

    private var _timeFont;
    private var _timeThinFont;
    private var _hrFont;
    private var _unitFont;
    private var _dateFont;
    private var _sunFont;
    private var _metricFont;
    private var _labelFont;
    private var _batteryFont;
    private var _aodDateFont;

    private var _bulb;
    private var _bulbNight;
    private var _robot;
    private var _robotNight;
    private var _heart;
    private var _sunriseIcon;
    private var _sunsetIcon;
    private var _floorsIcon;
    private var _stepsIcon;
    private var _recoveryIcon;

    // Sun course: by day sunrise -> sunset, by night last sunset -> next sunrise.
    // Computed when the current course ends (at sunrise or sunset) and every half hour.
    private var _courseStart = null;
    private var _courseEnd = null;
    // When the course was computed: redone every half hour, to follow a trip.
    private var _courseAt = 0;
    private const COURSE_MAX_AGE = 1800;
    private const WEATHER_MAX_AGE = 10800;
    private var _night = false;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _cx = dc.getWidth() / 2;
        _cy = dc.getHeight() / 2;
        _s = dc.getWidth() / 454.0;
        // Roundest vector face on the fenix 8, then rounder fallbacks, then a built-in font.
        var round = ["NanumGothicBold", "BionicBold", "RobotoMedium"];
        _timeFont = font(round, 124, Graphics.FONT_NUMBER_THAI_HOT);
        _timeThinFont = font(["RobotoRegular", "BionicMedium"], 124, Graphics.FONT_NUMBER_THAI_HOT);
        _hrFont = font(round, 40, Graphics.FONT_MEDIUM);
        _unitFont = font(round, 28, Graphics.FONT_SMALL);
        _dateFont = font(round, 22, Graphics.FONT_XTINY);
        _sunFont = font(round, 20, Graphics.FONT_XTINY);
        _metricFont = font(round, 31, Graphics.FONT_SMALL);
        _labelFont = font(round, 17, Graphics.FONT_XTINY);
        _batteryFont = font(round, 22, Graphics.FONT_XTINY);
        _aodDateFont = font(["RobotoRegular", "BionicMedium"], 19, Graphics.FONT_XTINY);

        _bulb = WatchUi.loadResource(Rez.Drawables.Bulb);
        _bulbNight = WatchUi.loadResource(Rez.Drawables.BulbNight);
        _robot = WatchUi.loadResource(Rez.Drawables.Robot);
        _robotNight = WatchUi.loadResource(Rez.Drawables.RobotNight);
        _heart = WatchUi.loadResource(Rez.Drawables.Heart);
        _sunriseIcon = WatchUi.loadResource(Rez.Drawables.Sunrise);
        _sunsetIcon = WatchUi.loadResource(Rez.Drawables.Sunset);
        _floorsIcon = WatchUi.loadResource(Rez.Drawables.Floors);
        _stepsIcon = WatchUi.loadResource(Rez.Drawables.Steps);
        _recoveryIcon = WatchUi.loadResource(Rez.Drawables.Recovery);
    }

    function onEnterSleep() as Void {
        _sleeping = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _sleeping = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Dc) as Void {
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }

        var now = Time.now();
        var date = Gregorian.info(now, Time.FORMAT_SHORT);
        // Hours and minutes come from the same moment as everything else.
        var clock = date;
        updateCourse(now);

        if (_sleeping && System.getDeviceSettings().requiresBurnInProtection) {
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
            dc.clear();
            drawAlwaysOn(dc, now, date, clock);
            return;
        }

        dc.setColor(BG, BG);
        dc.clear();
        drawSun(dc, now);
        drawHeartRate(dc);
        drawDate(dc, date);
        drawTime(dc, clock);
        drawMetrics(dc);
        drawRobot(dc);
    }

    // Always-on mode on AMOLED: no illustrations, few lit pixels, the whole face shifts a little every minute.
    private function drawAlwaysOn(dc, now, date, clock) {
        var dx = ((clock.min % 5) - 2) * p(2);
        var dy = (((clock.min / 5) % 5) - 2) * p(2);
        var r = p(ARC_R);

        dc.setColor(0x33373E, Graphics.COLOR_TRANSPARENT);
        for (var a = ARC_FROM; a >= ARC_TO; a -= DOT_STEP) {
            var pt = polar(a, r);
            dc.fillCircle(pt[0] + dx, pt[1] + dy, p(1.5));
        }
        var f = courseFraction(now);
        if (f != null) {
            var sun = polar(arcAngle(f), r);
            dc.setColor(0xF8C22E, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(p(2));
            dc.drawCircle(sun[0] + dx, sun[1] + dy, p(7));
        }

        var text = DAYS[date.day_of_week - 1].substring(0, 3) + " " + date.day.format("%d") + " " + MONTHS[date.month - 1];
        dc.setColor(0x8B929C, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx + dx, p(DATE_Y) + dy, _aodDateFont, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setColor(0x9AA0A8, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx + dx, p(TIME_Y) + dy, _timeThinFont, hhmmClock(clock), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Dotted arc. By day the bulb rides it from sunrise to sunset; by night the dots
    // turn lilac and the bulb, switched off, rides it from sunset to the next sunrise.
    private function drawSun(dc, now) {
        var r = p(ARC_R);
        var f = courseFraction(now);
        var sunAngle = (f != null) ? arcAngle(f) : null;
        var dots = _night ? NIGHT_DOTS : DOTS;
        if (_night) {
            drawStars(dc);
        }

        var i = 0;
        for (var a = ARC_FROM; a >= ARC_TO; a -= DOT_STEP) {
            if (sunAngle == null || (a - sunAngle).abs() > 6) {
                var pt = polar(a, r);
                dc.setColor(dots[i % dots.size()], Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(pt[0], pt[1], p(4));
            }
            i++;
        }
        if (sunAngle != null) {
            var sun = polar(sunAngle, r);
            // Both bulb images are 30 x 44 px.
            drawCentered(dc, _night ? _bulbNight : _bulb, sun[0], sun[1]);
        }

        // Left: start of the course (sunrise by day, sunset by night); right: its end.
        var lx = p(SUN_X);
        var rx = _cx * 2 - lx;
        drawCentered(dc, _night ? _sunsetIcon : _sunriseIcon, lx, p(SUN_ICON_Y));
        drawCentered(dc, _night ? _sunriseIcon : _sunsetIcon, rx, p(SUN_ICON_Y));
        dc.setColor(CREAM, Graphics.COLOR_TRANSPARENT);
        semiBoldText(dc, lx, p(SUN_TEXT_Y), _sunFont, hhmm(_courseStart), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        semiBoldText(dc, rx, p(SUN_TEXT_Y), _sunFont, hhmm(_courseEnd), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Heart rate above the date: heart, value and unit, centered as one line.
    private function drawHeartRate(dc) {
        var hr = heartRate();
        var value = (hr != null) ? hr.toString() : "--";
        var unit = "bpm";
        var hw = _heart.getWidth();
        var gap = p(10);
        var unitGap = p(7);
        var wv = dc.getTextWidthInPixels(value, _hrFont);
        var wu = dc.getTextWidthInPixels(unit, _unitFont);
        var x = _cx - (hw + gap + wv + unitGap + wu) / 2;
        var y = p(HR_Y);
        drawCentered(dc, _heart, x + hw / 2, y);
        x += hw + gap;
        dc.setColor(CREAM, Graphics.COLOR_TRANSPARENT);
        boldText(dc, x, y, _hrFont, value, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER, 1);
        x += wv + unitGap;
        boldText(dc, x, y + p(3), _unitFont, unit, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER, 1);
    }

    // Cream by day; at night the weekday turns lilac like the arc dots.
    private function drawDate(dc, date) {
        var weekday = DAYS[date.day_of_week - 1];
        var rest = " " + date.day.format("%d") + " " + MONTHS[date.month - 1];
        var justify = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
        var w1 = dc.getTextWidthInPixels(weekday, _dateFont);
        var x = _cx - (w1 + dc.getTextWidthInPixels(rest, _dateFont) + 1) / 2;
        dc.setColor(_night ? LILAC : CREAM, Graphics.COLOR_TRANSPARENT);
        semiBoldText(dc, x, p(DATE_Y), _dateFont, weekday, justify);
        dc.setColor(CREAM, Graphics.COLOR_TRANSPARENT);
        semiBoldText(dc, x + w1, p(DATE_Y), _dateFont, rest, justify);
    }

    // Small pale-yellow four-point stars: a diamond with thin points.
    private function drawStars(dc) {
        dc.setColor(STAR, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < STARS.size(); i++) {
            var x = p(STARS[i][0]);
            var y = p(STARS[i][1]);
            var r = STARS[i][2];
            var w = (r > 3) ? 1.3 : 1;
            dc.fillPolygon([[x, y - r], [x + w, y - w], [x + r, y], [x + w, y + w], [x, y + r], [x - w, y + w], [x - r, y], [x - w, y - w]]);
        }
    }

    private function drawTime(dc, clock) {
        dc.setColor(CREAM, Graphics.COLOR_TRANSPARENT);
        boldText(dc, _cx, p(TIME_Y), _timeFont, hhmmClock(clock), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER, 2);
    }

    // Floors, steps, recovery; thin purple dividers between the columns.
    private function drawMetrics(dc) {
        var am = ActivityMonitor.getInfo();
        var steps = (am.steps != null) ? am.steps : 0;
        var floors = null;
        if (am has :floorsClimbed) {
            floors = am.floorsClimbed;
        }
        var recovery = null;
        if (am has :timeToRecovery) {
            recovery = am.timeToRecovery;
        }

        var xs = [_cx - p(COLUMN_DX), _cx, _cx + p(COLUMN_DX)];
        var iconY = p(METRIC_ICON_Y);
        drawCentered(dc, _floorsIcon, xs[0], iconY);
        drawCentered(dc, _stepsIcon, xs[1], iconY);
        drawCentered(dc, _recoveryIcon, xs[2], iconY);

        metric(dc, xs[0], (floors != null) ? floors.toString() : "--", "ÉTAGES");
        metric(dc, xs[1], thousands(steps), "PAS");
        metric(dc, xs[2], (recovery != null) ? recovery.toString() + " h" : "--", "RÉCUP");

        dc.setColor(DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(p(2));
        for (var k = -1; k <= 1; k += 2) {
            var x = _cx + k * p(COLUMN_DX / 2);
            dc.drawLine(x, p(240), x, p(306));
        }
    }

    private function metric(dc, x, value, label) {
        dc.setColor(CREAM, Graphics.COLOR_TRANSPARENT);
        boldText(dc, x, p(METRIC_VALUE_Y), _metricFont, value, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER, 1);
        dc.setColor(LABEL, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, p(METRIC_LABEL_Y), _labelFont, label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // The robot peeks in at the bottom and holds the battery sign (sign text drawn here).
    private function drawRobot(dc) {
        // The night robot is cut exactly like the day one, so the sign stays in place.
        var robot = _night ? _robotNight : _robot;
        var x = _cx - robot.getWidth() / 2;
        var y = p(ROBOT_TOP);
        dc.drawBitmap(x, y, robot);

        var battery = System.getSystemStats().battery;
        var level = GREEN;
        if (battery < 15) {
            level = 0xE85D4F;
        } else if (battery < 30) {
            level = 0xF0A23B;
        }
        var text = battery.toNumber().toString() + " %";
        // Sign center inside the robot bitmap (166 x 116 px).
        var sx = x + _robot.getWidth() / 2;
        var sy = y + (_robot.getHeight() * SIGN_CENTER_Y_RATIO).toNumber();
        var bw = p(26);
        var bh = p(13);
        var gap = p(6);
        var tw = dc.getTextWidthInPixels(text, _batteryFont);
        var left = sx - (bw + p(3) + gap + tw) / 2;

        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(p(2));
        dc.drawRoundedRectangle(left, sy - bh / 2, bw, bh, p(3));
        dc.fillRectangle(left + bw, sy - bh / 4, p(3), bh / 2);
        var fill = ((bw - p(6)) * battery / 100).toNumber();
        if (fill > 0) {
            dc.setColor(level, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(left + p(3), sy - bh / 2 + p(3), fill, bh - p(6));
        }
        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        semiBoldText(dc, left + bw + p(3) + gap, sy, _batteryFont, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // --- data

    private function heartRate() {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        if (ActivityMonitor has :getHeartRateHistory) {
            var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
            if (sample != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
                return sample.heartRate;
            }
        }
        return null;
    }

    // Fraction of the current course elapsed (0 at its start, 1 at its end), null without sun times.
    private function courseFraction(now) {
        if (_courseStart == null || _courseEnd == null) {
            return null;
        }
        var a = _courseStart.value();
        var b = _courseEnd.value();
        if (b <= a) {
            return null;
        }
        var f = (now.value() - a).toFloat() / (b - a);
        if (f < 0) {
            f = 0.0;
        } else if (f > 1) {
            f = 1.0;
        }
        return f;
    }

    // Day: sunrise -> sunset. Night before midnight: today's sunset -> tomorrow's sunrise.
    // Night after midnight: yesterday's sunset -> today's sunrise.
    private function updateCourse(now) {
        var t = now.value();
        if (_courseStart != null && _courseEnd != null && t - _courseAt < COURSE_MAX_AGE
                && t >= _courseStart.value()
                && (_night ? t < _courseEnd.value() : t <= _courseEnd.value())) {
            return;
        }
        _courseStart = null;
        _courseEnd = null;
        _night = false;
        if (!(Toybox has :Weather) || !(Weather has :getSunrise)) {
            return;
        }
        var loc = location();
        if (loc == null) {
            return;
        }
        var rise = Weather.getSunrise(loc, now);
        var set = Weather.getSunset(loc, now);
        if (rise == null || set == null) {
            return;
        }
        var day = new Time.Duration(Gregorian.SECONDS_PER_DAY);
        var start = rise;
        var finish = set;
        var night = false;
        if (t < rise.value()) {
            start = Weather.getSunset(loc, now.subtract(day));
            finish = rise;
            night = true;
        } else if (t > set.value()) {
            start = set;
            finish = Weather.getSunrise(loc, now.add(day));
            night = true;
        }
        if (start != null && finish != null) {
            _courseStart = start;
            _courseEnd = finish;
            _courseAt = t;
            _night = night;
        }
    }

    // Best known position. A fresh weather report follows the phone, so it wins. Otherwise the
    // activity GPS, which carries no date, only counts when it moved since we last saw it.
    // Then the saved position, and as a last resort whatever is available.
    private function location() {
        var gps = null;
        var info = Activity.getActivityInfo();
        if (info != null && info.currentLocation != null) {
            gps = info.currentLocation;
        }
        var station = null;
        var fresh = false;
        if (Toybox has :Weather) {
            var cc = Weather.getCurrentConditions();
            if (cc != null && cc.observationLocationPosition != null) {
                station = cc.observationLocationPosition;
                fresh = cc.observationTime != null
                        && Time.now().value() - cc.observationTime.value() < WEATHER_MAX_AGE;
            }
        }
        var gpsMoved = gps != null && !samePlace(gps, Application.Storage.getValue("gps"));
        if (gpsMoved) {
            savePlace("gps", gps);
        }
        var loc = null;
        if (fresh) {
            loc = station;
        } else if (gpsMoved) {
            loc = gps;
        } else {
            var saved = Application.Storage.getValue("loc");
            if (saved instanceof Array && saved.size() == 2) {
                return new Position.Location({:latitude => saved[0], :longitude => saved[1], :format => :degrees});
            }
            loc = station != null ? station : gps;
        }
        if (loc != null) {
            savePlace("loc", loc);
        }
        return loc;
    }

    private function savePlace(key, loc) {
        var deg = loc.toDegrees();
        Application.Storage.setValue(key, [deg[0], deg[1]]);
    }

    // Within about 100 m of a place kept by savePlace().
    private function samePlace(loc, saved) {
        if (!(saved instanceof Array) || saved.size() != 2) {
            return false;
        }
        var deg = loc.toDegrees();
        return (deg[0] - saved[0]).abs() < 0.001 && (deg[1] - saved[1]).abs() < 0.001;
    }

    // --- helpers

    private function arcAngle(f) {
        return ARC_FROM - (ARC_FROM - ARC_TO) * f;
    }

    // Faux bold: the round face is light, so the text is stamped on a small square of offsets.
    private function boldText(dc, x, y, f, text, justify, w) {
        if (w <= 0) {
            dc.drawText(x, y, f, text, justify);
            return;
        }
        for (var i = -w; i <= w; i += w) {
            for (var j = -w; j <= w; j += w) {
                dc.drawText(x + i, y + j, f, text, justify);
            }
        }
    }

    // Lighter faux bold for small text: one extra pass, one pixel to the right.
    private function semiBoldText(dc, x, y, f, text, justify) {
        dc.drawText(x, y, f, text, justify);
        dc.drawText(x + 1, y, f, text, justify);
    }

    private function drawCentered(dc, bmp, x, y) {
        dc.drawBitmap((x - bmp.getWidth() / 2).toNumber(), (y - bmp.getHeight() / 2).toNumber(), bmp);
    }

    private function p(v) {
        return (v * _s).toNumber();
    }

    private function polar(deg, r) {
        var rad = Math.toRadians(deg);
        return [_cx + r * Math.cos(rad), _cy - r * Math.sin(rad)];
    }

    private function hhmmClock(clock) {
        return clock.hour.format("%02d") + ":" + clock.min.format("%02d");
    }

    private function hhmm(moment) {
        if (moment == null) {
            return "--:--";
        }
        var i = Gregorian.info(moment, Time.FORMAT_SHORT);
        return i.hour.format("%02d") + ":" + i.min.format("%02d");
    }

    private function thousands(n) {
        var s = n.toString();
        if (n < 1000) {
            return s;
        }
        var cut = s.length() - 3;
        return s.substring(0, cut) + " " + s.substring(cut, s.length());
    }

    // Scalable font when the watch has one, built-in font otherwise.
    private function font(faces, size, fallback) {
        if (Graphics has :getVectorFont) {
            var f = Graphics.getVectorFont({:face => faces, :size => p(size)});
            if (f != null) {
                return f;
            }
        }
        return fallback;
    }
}
