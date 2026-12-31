//! StarTime watchface: concept 3d "Impossible Watch" (Tarka-stijl)
//! Garmin Fenix 7 Pro (260x260), Connect IQ 5+ / Monkey C
//!
//! App-entry is StarTimeApp (Application.AppBase); die levert de watchface-view
//! en het instellingenmenu op het horloge (getSettingsView, API 3.2.0+).
//!
//! Ontwerp (260px ontwerpruimte, alles schaalt mee met het scherm):
//!   - Witte wijzerplaat met 3 "knoppen": 100k (linksboven), 10k (rechtsboven),
//!     1k (linksonder, met eigen oranje halo). Gedeelde oranje pill achter de
//!     twee bovenste knoppen.
//!   - Geen cijfers in de knoppen; per knop een ROOD voortgangsstipje dat 1
//!     rondje per decennium draait (van 12 uur, met de klok mee).
//!   - Knoppen lijken verhoogd: grijze slagschaduw onder-rechts + wit
//!     highlight-boogje linksboven (geen gradients: MIP-scherm dithert die).
//!   - 100-uur-dot-matrix (2x5) in het midden, oranje gevuld / grijs leeg.
//!   - Digitale 24u-tijd rechtsonder; kiest zelf de grootste font die past
//!     (TIME_MAX_W), zodat het leesbaar blijft zonder tegen de rest aan te
//!     schuren.
//!
//! Benodigde properties (resources/resources.xml, type number):
//!   StartYear, StartMonth, StartDay, StartHour -> startmoment lokale tijd
//!   HourOffset                                -> correctie in uren (mag 0)

import Toybox.Lang;
import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.System;
import Toybox.Math;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Application;
import Toybox.Application.Properties;

// ======================================================================
// APP: entry-klasse. Connect IQ roept getSettingsView() HIER aan, niet op
// de WatchFace-klasse.
// ======================================================================
class StarTimeApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        // WatchFace is zelf View (en InputDelegate), dus geen aparte delegate nodig.
        return [ new StarTimeView() ];
    }

    function getSettingsView() {
        var delegate = new StarTimeSettingsDelegate();
        return [ new StarTimeSettingsView(delegate), delegate ];
    }
}

class StarTimeView extends WatchUi.WatchFace {

    // Palet (24-bit, geen ARGB: MIP dithert half-transparant).
    static const COLOR_BG     = 0x000000;   // achtergrond buiten de wijzerplaat
    static const COLOR_DIAL   = 0xFFFFFF;   // witte wijzerplaat
    static const COLOR_BTN    = 0xEEEEEE;   // knop-vlak (net niet wit, dan is de
                                            // witte highlight-boog zichtbaar)
    static const COLOR_EDGE   = 0xAAAAAA;   // dunne knoprand
    static const COLOR_SHADOW = 0x555555;   // slagschaduw (verhoogd-effect)
    static const COLOR_ORANGE = 0xFF5500;   // pill / halo / gevulde dots
    static const COLOR_DOT    = 0xFF2200;   // rode voortgangsstipjes
    static const COLOR_EMPTY  = 0x999999;   // lege 100u-dots (omtrek)
    static const COLOR_TEXT  = 0x000000;   // captions + tijd

    // Max breedte (ontwerppx) van de digitale tijd; grotere font wordt
    // afgevallen naar de kleinere. Tweak hier om "te passen en te meten".
    static const TIME_MAX_W = 112;

    // Schaal/HUD: ontwerp is 260x260 (middelpunt 130,130); px()/py() vertalen
    // ontwerpcoordinaten naar het werkelijke scherm.
    var mCx = 130;
    var mCy = 130;
    var mScale = 1.0f;

    function initialize() {
        WatchFace.initialize();
    }

    // Afgerond naar hele ontwerppixels: dc.drawText() eist Lang.Number
    // (geen Float) voor x/y. Op grotere schermen blijft de afronding < 1px.
    private function px(x as Lang.Number) as Lang.Number {
        return (mCx + (x - 130) * mScale).toNumber();
    }

    private function py(y as Lang.Number or Lang.Float) as Lang.Number {
        return (mCy + (y - 130) * mScale).toNumber();
    }

    // ------------------------------------------------------------------
    // Totaal verstreken uren sinds het startmoment ( lokale muurtijd,
    // tz-offset in seconden meegenomen ).
    // ------------------------------------------------------------------
    private function getElapsedHours() as Lang.Float {
        var nowSec = Time.now().value().toLong();

        var startMoment = Gregorian.moment({
            :year   => Properties.getValue("StartYear") as Lang.Number,
            :month  => Properties.getValue("StartMonth") as Lang.Number,
            :day    => Properties.getValue("StartDay") as Lang.Number,
            :hour   => Properties.getValue("StartHour") as Lang.Number,
            :minute => 0,
            :second => 0
        });
        // Gregorian.moment interpreteert de velden als UTC; trek de huidige
        // timezone-offset af om lokale muurtijd te benaderen.
        // NB: timeZoneOffset is in SECONDEN (geen minuten!).
        var tzOffsetSec = System.getClockTime().timeZoneOffset;
        var startSec = startMoment.value().toLong() - tzOffsetSec;

        var offsetUur = Properties.getValue("HourOffset");
        var extra = (offsetUur == null) ? 0.0f : offsetUur.toFloat();

        var hours = (nowSec - startSec).toFloat() / 3600.0f + extra;
        return (hours < 0.0f) ? 0.0f : hours;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(COLOR_BG, COLOR_BG);
        dc.clear();

        mCx = dc.getWidth() / 2;
        mCy = dc.getHeight() / 2;
        mScale = (dc.getWidth() / 2) / 130.0f;

        var clockTime = System.getClockTime();
        var hours = getElapsedHours();
        var hTotal = hours.toNumber();   // Number (float) maar < 2^24, modulo is veilig

        // --------------------------------------------------------------
        // 1. Witte wijzerplaat + oranje pill achter de twee bovenste knoppen
        // --------------------------------------------------------------
        dc.setColor(COLOR_DIAL, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(mCx, mCy, 124 * mScale);

        dc.setColor(COLOR_ORANGE, Graphics.COLOR_TRANSPARENT);
        // Pill = rechthoek + twee eindcirkels (geen fillRoundedRectangle nodig).
        dc.fillRectangle(px(76), py(26), 108 * mScale, 90 * mScale);
        dc.fillCircle(px(76), py(71), 45 * mScale);
        dc.fillCircle(px(184), py(71), 45 * mScale);

        // --------------------------------------------------------------
        // 2. Knoppen (verhoogd: schaduw -> vul -> rand -> highlight)
        //    1k-knop krijgt eerst zijn eigen oranje halo (met schaduw).
        // --------------------------------------------------------------
        dc.setColor(COLOR_SHADOW, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(px(68) + 4 * mScale, py(192) + 5 * mScale, 33 * mScale);
        dc.setColor(COLOR_ORANGE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(px(68), py(192), 32 * mScale);

        drawRaisedButton(dc, 75, 71, 34, true);
        drawRaisedButton(dc, 185, 71, 34, true);
        drawRaisedButton(dc, 68, 192, 26, false);   // schaduw zit al om de halo

        // --------------------------------------------------------------
        // 3. Rode voortgangsstipjes: 1 rondje per decennium, vanaf 12 uur
        //    met de klok mee. 47.311u -> 47% / 73% / 31%.
        // --------------------------------------------------------------
        drawProgressDot(dc, 75, 71, 34, (hTotal % 100000) / 100000.0f);
        drawProgressDot(dc, 185, 71, 34, (hTotal % 10000) / 10000.0f);
        drawProgressDot(dc, 68, 192, 26, (hTotal % 1000) / 1000.0f);

        // --------------------------------------------------------------
        // 4. Captions (geen cijfers in de knoppen, units eronder) in het
        //    mini-bitmapfont (kleiner dan FONT_XTINY; gegenereerd in CI).
        // --------------------------------------------------------------
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(px(75), py(128), miniFont(), "100k", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(px(185), py(128), miniFont(), "10k", Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(px(68), py(234), miniFont(), "1k", Graphics.TEXT_JUSTIFY_CENTER);

        // --------------------------------------------------------------
        // 5. 100-uur-dot-matrix (2x5), links van het tijd-blok.
        //    47.311u -> 11 uur in de honderd -> 1 gevulde dot.
        // --------------------------------------------------------------
        var filled = Math.floor((hTotal % 100) / 10.0f).toNumber();
        var idx = 0;
        for (var row = 0; row < 2; row++) {
            for (var col = 0; col < 5; col++) {
                var dx = 104 + col * 13;   // matrix op dial-centrum (130)
                var dy = 113.5 + row * 13;
                if (idx < filled) {
                    dc.setColor(COLOR_ORANGE, Graphics.COLOR_TRANSPARENT);
                    dc.fillCircle(px(dx), py(dy), 5 * mScale);
                } else {
                    dc.setColor(COLOR_EMPTY, Graphics.COLOR_TRANSPARENT);
                    dc.drawCircle(px(dx), py(dy), 3.5 * mScale);
                }
                idx++;
            }
        }
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(px(130), py(152), miniFont(), "100u", Graphics.TEXT_JUSTIFY_CENTER);

        // --------------------------------------------------------------
        // 6. Digitale 24u-tijd rechtsonder. Grootste font dat in
        //    TIME_MAX_W past; recht uitgelijnd zodat de rechterrand netjes
        //    binnen de wijzerplaat blijft en er ruimte overblijft naar de
        //    dot-matrix en de 1k-knop.
        // --------------------------------------------------------------
        var timeStr = pad2(clockTime.hour) + ":" + pad2(clockTime.min);
        var limit = TIME_MAX_W * mScale;
        // NB: FONT_XTREME bestaat alleen op AMOLED-toestellen; op de MIP-Fenix
        // is hij niet gedefinieerd (compile-error). De FONT_NUMBER_* -fonts zijn
        // speciaal voor tijden gemaakt (dus inclusief ":").
        var font = Graphics.FONT_NUMBER_HOT;
        if (dc.getTextWidthInPixels(timeStr, font) > limit) {
            font = Graphics.FONT_NUMBER_MEDIUM;
        }
        if (dc.getTextWidthInPixels(timeStr, font) > limit) {
            font = Graphics.FONT_NUMBER_MILD;
        }
        if (dc.getTextWidthInPixels(timeStr, font) > limit) {
            font = Graphics.FONT_LARGE;
        }
        // Verticaal gecentreerd (VCENTER) rond py(192): zelfde hoogte als de
        // 1k-knop links. De baseline-variant zakte bij hoge fonts onder de
        // wijzerplaat uit.
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(px(200), py(192), font, timeStr, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // ------------------------------------------------------------------
    // "Verhoogde" knop: grijze slagschaduw onder-rechts, iets-grijze vul,
    // dunne rand en een wit highlight-boogje linksboven (chord, pen 2px).
    // Geen gradients: MIP dithert die naar stippel; vast grijs is cleaner.
    // ------------------------------------------------------------------
    private function drawRaisedButton(dc as Dc, x as Lang.Number, y as Lang.Number, r as Lang.Number, withShadow as Lang.Boolean) as Void {
        if (withShadow) {
            dc.setColor(COLOR_SHADOW, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(px(x) + 4 * mScale, py(y) + 5 * mScale, (r + 1) * mScale);
        }
        dc.setColor(COLOR_BTN, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(px(x), py(y), r * mScale);
        dc.setColor(COLOR_EDGE, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(px(x), py(y), r * mScale);

        // Highlight: korte chord linksboven (ca. 200-250 graden).
        var a1 = Math.PI * 1.09;
        var a2 = Math.PI * 1.41;
        var rr = (r - 3) * mScale;
        dc.setColor(COLOR_DIAL, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2 * mScale);
        dc.drawLine(px(x) + rr * Math.cos(a1), py(y) + rr * Math.sin(a1),
                    px(x) + rr * Math.cos(a2), py(y) + rr * Math.sin(a2));
        dc.setPenWidth(1);
    }

    // Rood stipje op de knop zelf: hoek = -90deg + frac * 360deg (met de klok
    // mee vanaf 12 uur), op radius r-10 zodat hij net binnen de rand valt.
    private function drawProgressDot(dc as Dc, x as Lang.Number, y as Lang.Number, r as Lang.Number, frac as Lang.Float) as Void {
        var ang = (-Math.PI / 2.0f) + frac * 2.0f * Math.PI;
        var rd = (r - 10) * mScale;
        dc.setColor(COLOR_DOT, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(px(x) + rd * Math.cos(ang), py(y) + rd * Math.sin(ang), 5 * mScale);
    }

    private function pad2(v as Lang.Number) as Lang.String {
        return (v < 10 ? "0" : "") + v.toString();
    }

    // Custom font moet via loadResource() geladen worden; Rez.Fonts.FontMini
    // is alleen een resource-ID (WatchUi.FontResource na loading).
    private function miniFont() {
        return Application.loadResource(Rez.Fonts.FontMini);
    }
}

// ======================================================================
// ON-DEVICE SETTINGS (API 3.2.0+)
// ======================================================================

// NB: BehaviorDelegate (niet InputDelegate).
class StarTimeSettingsDelegate extends WatchUi.BehaviorDelegate {
    var cursor = 0;   // 0..5: geselecteerde rij

    function initialize() {
        BehaviorDelegate.initialize();
    }
    static const ROW_COUNT = 6;

    private function rowDef(i as Lang.Number) as Lang.Array {
        if (i == 0) { return ["StartYear",  "Start: jaar",      1970, 2100, false]; }
        if (i == 1) { return ["StartMonth", "Start: maand",     1,    12,   false]; }
        if (i == 2) { return ["StartDay",   "Start: dag",       1,    31,   false]; }
        if (i == 3) { return ["StartHour",  "Start: uur",       0,    23,   false]; }
        if (i == 4) { return ["HourOffset", "Uurcorrectie",     -100, 100,  false]; }
        return         ["ShowSeconds", "Seconden in kern", 0,    1,    true];
    }

    public function currentValue(i as Lang.Number) as Lang.Number {
        var d = rowDef(i);
        var v = Properties.getValue(d[0]);
        if (d[4] == true) {
            return ((v as Lang.Boolean) == true) ? 1 : 0;
        }
        return v as Lang.Number;
    }

    public function valueString(i as Lang.Number) as Lang.String {
        var d = rowDef(i);
        var v = currentValue(i);
        if (d[4] == true) {
            return (v == 1) ? "Aan" : "Uit";
        }
        return v.toString();
    }

    public function getCursor() as Lang.Number { return cursor; }

    function onNextPage() as Lang.Boolean {
        cursor = (cursor + 1) % ROW_COUNT;
        WatchUi.requestUpdate();
        return true;
    }

    function onPreviousPage() as Lang.Boolean {
        cursor = (cursor + ROW_COUNT - 1) % ROW_COUNT;
        WatchUi.requestUpdate();
        return true;
    }

    function onSelect() as Lang.Boolean {
        var d = rowDef(cursor);
        var startIndex = currentValue(cursor) - d[2];
        var picker = new WatchUi.Picker({
            :title => new WatchUi.Text({
                :text => d[1],
                :locX => WatchUi.LAYOUT_HALIGN_CENTER,
                :locY => 40,
                :color => 0xFFD700,
                :font => Graphics.FONT_SMALL
            }),
            :pattern => [ new StarTimePickerFactory(d[2], d[3], d[4]) ],
            :defaults => [ startIndex ]
        });
        WatchUi.pushView(picker, new StarTimePickerDelegate(d[0], d[4]), WatchUi.SLIDE_IMMEDIATE);
        return true;
    }
}

class StarTimePickerFactory extends WatchUi.PickerFactory {
    var min as Lang.Number;
    var max as Lang.Number;
    var isBool as Lang.Boolean;

    function initialize(minValue as Lang.Number, maxValue as Lang.Number, booleanField as Lang.Boolean) {
        PickerFactory.initialize();
        min = minValue;
        max = maxValue;
        isBool = booleanField;
    }

    function getSize() as Lang.Number {
        return max - min + 1;
    }

    function getDrawable(item as Lang.Number, isSelected as Lang.Boolean) {
        var v = min + item;
        var txt;
        if (isBool) {
            txt = (v == 1) ? "Aan" : "Uit";
        } else {
            txt = v.toString();
        }
        return new WatchUi.Text({
            :text => txt,
            :locX => WatchUi.LAYOUT_HALIGN_CENTER,
            :locY => WatchUi.LAYOUT_VALIGN_CENTER,
            :color => (isSelected ? 0xFFD700 : 0xDDDDDD),
            :font => Graphics.FONT_MEDIUM
        });
    }

    function getValue(item as Lang.Number) {
        return min + item;
    }
}

class StarTimePickerDelegate extends WatchUi.PickerDelegate {
    var propertyId as Lang.String;
    var isBool as Lang.Boolean;

    function initialize(id as Lang.String, booleanField as Lang.Boolean) {
        PickerDelegate.initialize();
        propertyId = id;
        isBool = booleanField;
    }

    // NB: geen type-annotatie herdeclareren in een override.
    function onAccept(values) as Lang.Boolean {
        var value = values[0];
        if (isBool) {
            Application.getApp().setProperty(propertyId, (value == 1));
        } else {
            Application.getApp().setProperty(propertyId, value);
        }
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return true;
    }

    function onCancel() as Lang.Boolean {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        return true;
    }
}

// Instellingen-scherm: lijst met 6 rijen, cursor in goud.
class StarTimeSettingsView extends WatchUi.View {
    var delegate;

    function initialize(settingsDelegate) {
        View.initialize();
        delegate = settingsDelegate;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(0x0A1931, 0x0A1931);
        dc.clear();

        var cx = dc.getWidth() / 2;

        dc.setColor(0xFFD700, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 18, Graphics.FONT_SMALL, "StarTime", Graphics.TEXT_JUSTIFY_CENTER);

        var y = 52;
        for (var i = 0; i < StarTimeSettingsDelegate.ROW_COUNT; i++) {
            var selected = (i == delegate.getCursor());
            dc.setColor(selected ? 0xFFD700 : 0xDDDDDD, Graphics.COLOR_TRANSPARENT);
            if (selected) {
                dc.drawText(16, y, Graphics.FONT_SMALL, ">", Graphics.TEXT_JUSTIFY_LEFT);
            }
            dc.drawText(30, y, Graphics.FONT_SMALL, label(i), Graphics.TEXT_JUSTIFY_LEFT);
            dc.drawText(dc.getWidth() - 14, y, Graphics.FONT_SMALL, delegate.valueString(i), Graphics.TEXT_JUSTIFY_RIGHT);
            y += 26;
        }

        dc.setColor(0x8899AA, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, dc.getHeight() - 16, Graphics.FONT_TINY, "START = wijzigen  |  BACK = klaar", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function label(i as Lang.Number) as Lang.String {
        var d = [ "Start: jaar", "Start: maand", "Start: dag", "Start: uur", "Uurcorrectie", "Seconden in kern" ];
        return d[i];
    }
}
