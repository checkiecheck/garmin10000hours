
//! StarTime watchface: draaiende uren-schijven (minuten / 24u / 10k / 100k / 1M)
//! Garmin Fenix 7 Pro (260x260), Connect IQ 5+ / Monkey C
//!
//! App-entry is StarTimeApp (Application.AppBase); die levert de watchface-view
//! én het instellingenmenu op het horloge (getSettingsView, API 3.2.0+).
//!
//! Benodigde properties (resources/resources.xml, type number):
//!   StartYear, StartMonth, StartDay, StartHour  -> startmoment lokale tijd
//!   HourOffset                                 -> correctie in uren (mag 0 zijn)
//!   ShowSeconds (optioneel, boolean)           -> tweede-teller meenemen in kern
//!
//! LET OP: een watchface krijgt normaal 1x per minuut een update. Wil je een
//! vloeiende seconden-beweging, kijk dan naar partial updates / onPartialUpdate
//! in de Connect IQ 5+ docs (koste extra batterij).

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
// de WatchFace-klasse. Zonder deze klasse verschijnt het instellingenmenu
// op het horloge niet.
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

    // Palet: houd alle kleuren hier bij elkaar (24-bit, geen ARGB!)
    static const COLOR_BG_RING = 0x0A1931;   // donkerblauw
    static const COLOR_BG_CORE = 0x050E21;   // diep navy kern
    static const COLOR_WINDOW  = 0x14335C;   // leesvenster (vulkleur, geen alpha)
    static const COLOR_GOLD    = 0xC5A059;   // ringen / ster
    static const COLOR_BRIGHT  = 0xFFFFFF;   // actieve waarde: puur wit
    static const COLOR_INACT   = 0x8FA3BC;   // inactieve labels: blauwgrijs
    // Goud blijft alleen voor lijnen, ticks en de ster.

    static const R_KERN  = 32;   // minuten
    static const R_24H   = 54;
    static const R_1K    = 76;
    static const R_10K   = 98;
    static const R_100K  = 124;  // buitenrand. Max ~120 om "900k" bij 3/9 uur
                                 // volledig op het ronde scherm (straal 130) te
                                 // houden; 124 accepteert ~3px clip daar.

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        // Hier later evt. custom fonts laden via Loader/ResourceManager.
    }

    // ------------------------------------------------------------------
    // Totaal verstreken uren sinds het startmoment.
    // StartYear/Month/Day/Hour wordt geinterpreteerd met de timezone-offset
    // van dat moment (afronding tot 1u, verwaarloosbaar tegenover een
    // 100.000u-schaal).
    // ------------------------------------------------------------------
    private function getElapsedHours() as Lang.Float {
        var nowSec = Time.now().value().toLong();
        var startSec;

        var startMoment = Gregorian.moment({
            :year   => Properties.getValue("StartYear") as Lang.Number,
            :month  => Properties.getValue("StartMonth") as Lang.Number,
            :day    => Properties.getValue("StartDay") as Lang.Number,
            :hour   => Properties.getValue("StartHour") as Lang.Number,
            :minute => 0,
            :second => 0
        });
        // Gregorian.moment interpreteert de velden als UTC; trek de
        // huidige timezone-offset af om lokale muurtijd te benaderen.
        // (Kleine afwijking bij DST-wissels: max. 1u op 100.000u.)
        // NB: timeZoneOffset is in SECONDEN (geen minuten!).
        var tzOffsetSec = System.getClockTime().timeZoneOffset;
        startSec = startMoment.value().toLong() - tzOffsetSec;

        var offsetUur = Properties.getValue("HourOffset");
        var extra = (offsetUur == null) ? 0.0f : offsetUur.toFloat();

        var hours = (nowSec - startSec).toFloat() / 3600.0f + extra;
        return (hours < 0.0f) ? 0.0f : hours;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(COLOR_BG_RING, COLOR_BG_RING);
        dc.clear();

        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;

        // Ontwerp is gemaakt voor 260x260 (straal 130); schaal alle radii
        // mee met het werkelijke scherm, zodat grotere Fenix-modellen
        // (280px MIP, 454px AMOLED) de volle diameter benutten.
        var scale = (dc.getWidth() / 2) / 130.0;
        var rKern = R_KERN * scale;
        var r24h = R_24H * scale;
        var r1k = R_1K * scale;
        var r10k = R_10K * scale;
        var r100k = R_100K * scale;

        var clockTime = System.getClockTime();
        var min = clockTime.min;
        var uur24 = clockTime.hour;
        var totalHours = getElapsedHours();

        // --------------------------------------------------------------
        // Achtergrondschijven
        // --------------------------------------------------------------
        dc.setColor(COLOR_BG_RING, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, r100k + 6 * scale);
        dc.setColor(COLOR_BG_CORE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, rKern);

        // --------------------------------------------------------------
        // LOOKING GLASS: vulkleur van het leesvenster EERST, zodat de
        // ringcijfers op 12 uur er BOVENOP getekend worden (fix: eerst
        // fillRectangle dan de ringen, anders schildert het vlak de
        // actieve cijfers weg). Rand + rode lijn pas na de ringen.
        // --------------------------------------------------------------
        var halfW = 11 * scale;   // smaller leesvenster (was 15)
        var topY = cy - r100k - 6 * scale;
        var winH = (r100k - rKern) + 10 * scale;

        dc.setColor(COLOR_WINDOW, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(cx - halfW, topY, halfW * 2, winH);

        // --------------------------------------------------------------
        // 1. KERN: minuten (0-59). 4 labels (00/15/30/45) + minorticks per minuut.
        // --------------------------------------------------------------
        var sec = clockTime.sec;
        var minSmooth = (ShowSeconds() ? min + sec / 60.0f : min);
        var minFrac = minSmooth / 60.0f;
        drawTicks(dc, cx, cy, rKern - 4 * scale, rKern - 1 * scale, 60, COLOR_GOLD, 15);
        drawRing(dc, cx, cy, rKern, minFrac, 4, 15, LABEL_MIN, COLOR_INACT, true);

        // Centraal digitaal readout (Tarka-achtig): totaal verstreken
        // uren, direct afleesbaar in de kern. De ringen eromheen blijven
        // de draaiende voortgangsschijven per decennium.
        dc.setColor(COLOR_BRIGHT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy, Graphics.FONT_XTINY, formatHours(totalHours), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // --------------------------------------------------------------
        // 2. SCHIJF 1: 24 uur. 12 labels per 2u + ticks per uur.
        // --------------------------------------------------------------
        var hFrac = (uur24 + min / 60.0f) / 24.0f;
        drawTicks(dc, cx, cy, r24h - 4 * scale, r24h - 1 * scale, 24, COLOR_GOLD, 2);
        drawRing(dc, cx, cy, r24h, hFrac, 12, 2, LABEL_UUR, COLOR_INACT, false);

        // --------------------------------------------------------------
        // 3. SCHIJF 2: 10.000 uur (0..9000, per 1000u). Het 100-uurscijfer
        //    slaan we bewust over (1 stap per ~4 dagen is te fijn); zo krijgt
        //    de buitenring de 100.000voud-cijfers cadeau.
        // --------------------------------------------------------------
        var frac10k = totalHours / 10000.0f;
        drawRing(dc, cx, cy, r1k, frac10k, 10, 1000, LABEL_K, COLOR_INACT, false);

        // --------------------------------------------------------------
        // 4. SCHIJF 3: 100.000 uur (0..90000, per 10000u)
        // --------------------------------------------------------------
        var frac100k = totalHours / 100000.0f;
        drawRing(dc, cx, cy, r10k, frac100k, 10, 10000, LABEL_K, COLOR_INACT, false);

        // --------------------------------------------------------------
        // 5. RAND: 1.000.000 uur (0..900000, per 100000u) -> tot 999.999u
        //    leesbaar (~114 jaar), zonder extra ring: zelfde vijf radii.
        // --------------------------------------------------------------
        var frac1m = totalHours / 1000000.0f;
        drawRing(dc, cx, cy, r100k, frac1m, 10, 100000, LABEL_K, COLOR_INACT, false);

        // --------------------------------------------------------------
        // Gouden scheidsringen
        // --------------------------------------------------------------
        dc.setColor(COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, rKern);
        dc.drawCircle(cx, cy, r24h);
        dc.drawCircle(cx, cy, r1k);
        dc.drawCircle(cx, cy, r10k);
        dc.drawCircle(cx, cy, r100k);

        // --------------------------------------------------------------
        // LOOKING GLASS, deel 2: rand van het venster + rode lijn op 12 uur
        // ( na de ringen, zodat ze over de cijfers heen liggen).
        // --------------------------------------------------------------
        dc.setColor(COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(cx - halfW, topY, halfW * 2, winH);

        dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);   // dikkere rode leeslijn (was 2)
        dc.drawLine(cx, topY - 2 * scale, cx, cy - rKern + 2 * scale);
        dc.setPenWidth(1);
    }

    // ------------------------------------------------------------------
    // Teken een roterende cijferring. De actieve waarde (die onder de
    // rode lijn staat) krijgt de highlight-kleur.
    // ------------------------------------------------------------------
    // plain=true: label als gewone horizontale tekst (kern, voor leesbaarheid).
    // Vergrootglas: het actieve label onder de rode lijn is een maat groter
    // (FONT_TINY) dan de inactieve (FONT_XTINY).
    private function drawRing(dc as Dc, cx as Lang.Number, cy as Lang.Number, radius as Lang.Number, frac as Lang.Float, steps as Lang.Number, step as Lang.Number, labelType as Lang.Number, color as Lang.Number, plain as Lang.Boolean) as Void {
        // floor i.p.v. round: het cijfer dat nog NIET voltooid is, anders kan
        // de verticale lezing inconsequent worden (bv. "57k" i.p.v. "47k").
        var active = Math.floor(frac * steps).toNumber() % steps;   // toNumber(): strenge typecheck (-l 2+) weigert % op Float
        for (var i = 0; i < steps; i++) {
            // Schermcoordinaten: +hoek = met de klok mee. Min baseAngle laat
            // de schijf tegen de klok in draaien; actieve waarde op 12u.
            var angle = (-Math.PI / 2.0) + (i * 2.0 * Math.PI / steps) - (frac * 2.0 * Math.PI);
            var ca = Math.cos(angle);
            var sa = Math.sin(angle);

            var label = formatLabel(i * step, labelType);
            dc.setColor((i == active) ? COLOR_BRIGHT : color, Graphics.COLOR_TRANSPARENT);

            var font = (plain || i == active) ? Graphics.FONT_TINY : Graphics.FONT_XTINY;

            // Kern: horizontaal, zodat de minuten direct af te lezen zijn.
            if (plain) {
                var px = cx + radius * ca;
                var py = cy + radius * sa;
                dc.drawText(px, py, font, label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                continue;
            }

            // Boog-tekst: CI kan tekst niet roteren, dus per karakter tekenen
            // (elk teken rechtop) op posities langs de raaklijn. Exact op
            // 12/3/6/9 uur; ertussenin volgt de tekst de ronding van de ring.
            // Raaklijn-richting op dit punt: (-sin, cos).
            var total = dc.getTextWidthInPixels(label, font);
            var nChars = label.length();
            var adv = 0;
            for (var c = 0; c < nChars; c++) {
                var ch = label.substring(c, c + 1);
                var cw = dc.getTextWidthInPixels(ch, font);
                var along = adv + (cw / 2.0) - (total / 2.0);   // positie t.o.v. label-midden
                var tx = cx + radius * ca - along * sa;
                var ty = cy + radius * sa + along * ca;
                dc.drawText(tx, ty, font, ch, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
                adv += cw;
            }
        }
    }

    // Minorticks langs een ring (bijv. 60 tikken = elke minuut).
    // skipEvery > 0: sla de tick over op elke label-positie (elke N), zodat
    // het label vrij op de cirkellijn kan liggen.
    private function drawTicks(dc as Dc, cx as Lang.Number, cy as Lang.Number, rIn as Lang.Number, rOut as Lang.Number, count as Lang.Number, color as Lang.Number, skipEvery as Lang.Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < count; i++) {
            if (skipEvery > 0 && (i % skipEvery) == 0) { continue; }
            var a = (-Math.PI / 2.0) + (i * 2.0 * Math.PI / count);
            var ca = Math.cos(a);
            var sa = Math.sin(a);
            dc.drawLine(cx + rIn * ca, cy + rIn * sa, cx + rOut * ca, cy + rOut * sa);
        }
    }

    // 47311 -> "47.311u"; 1000000 -> "1.000.000u"
    private function formatHours(h as Lang.Float) as Lang.String {
        var n = h.toNumber();
        var s = n.toString();
        var out = "";
        var len = s.length();
        for (var i = 0; i < len; i++) {
            out = s.substring(len - 1 - i, len - i) + out;
            var rest = i + 1;
            if ((rest % 3 == 0) && (rest < len)) {
                out = "." + out;
            }
        }
        return out + "u";
    }

    private function formatLabel(val as Lang.Number, labelType as Lang.Number) as Lang.String {
        if (labelType == LABEL_K) {
            if (val >= 1000) {
                return (val / 1000).toString() + "k";
            }
            return val.toString();
        }
        if (labelType == LABEL_MIN) {
            return (val < 10 ? "0" : "") + val.toString();
        }
        return val.toString();  // LABEL_UUR
    }

    private function ShowSeconds() as Lang.Boolean {
        var v = Properties.getValue("ShowSeconds");
        return (v != null) ? v as Lang.Boolean : false;
    }

    static const LABEL_MIN = 0;
    static const LABEL_UUR = 1;
    static const LABEL_K = 2;
}

// ======================================================================
// ON-DEVICE SETTINGS (API 3.2.0+)
// Via StarTimeApp.getSettingsView() verschijnen deze instellingen in het
// systeem Watch Face-menu op het horloge. Wijzigingen worden direct met
// AppBase.setProperty() opgeslagen (deprecated maar functioneel in CI 5;
// Properties heeft geen setter-API) en worden bij de volgende update
// opgepakt.
// ======================================================================

// NB: BehaviorDelegate (niet InputDelegate): onNextPage/onPreviousPage/
// onSelect heten "behaviors" en worden alleen via BehaviorDelegate aangeroepen.
class StarTimeSettingsDelegate extends WatchUi.BehaviorDelegate {
    var cursor = 0;   // 0..5: geselecteerde rij

    function initialize() {
        BehaviorDelegate.initialize();
    }
    static const ROW_COUNT = 6;

    // Rij-definities: [propertyId, label, min, max, isBoolean]
    private function rowDef(i as Lang.Number) as Lang.Array {
        if (i == 0) { return ["StartYear",  "Start: jaar",      1970, 2100, false]; }
        if (i == 1) { return ["StartMonth", "Start: maand",     1,    12,   false]; }
        if (i == 2) { return ["StartDay",   "Start: dag",       1,    31,   false]; }
        if (i == 3) { return ["StartHour",  "Start: uur",       0,    23,   false]; }
        if (i == 4) { return ["HourOffset", "Uurcorrectie",     -100, 100,  false]; }
        return         ["ShowSeconds", "Seconden in kern", 0,    1,    true];
    }

    // Huidige waarde van een rij (met fallback op de resource-default).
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
        var startIndex = currentValue(cursor) - d[2];   // index binnen de range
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

// Picker-fabriek voor numerieke waarden (en aan/uit als boolean).
// NB: getDrawable/getValue ontvangen de ITEM-INDEX (0..n-1), niet de waarde.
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

    // onAccept ontvangt een Lang.Array (een element per pattern-kolom).
    // NB: geen type-annotatie herdeclareren in een override (monkeyc-error).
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

    // BACK in de picker: sluit zonder op te slaan. popView() wordt door
    // de Picker NIET automatisch aangeroepen.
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
