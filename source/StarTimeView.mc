
//! StarTime watchface: draaiende uren-schijven (minuten / 24u / 1k / 10k / 100k)
//! Garmin Fenix 7 Pro (260x260), Connect IQ 5+ / Monkey C
//!
//! Benodigde properties (resources/resources.xml, type number):
//!   StartYear, StartMonth, StartDay, StartHour  -> startmoment lokale tijd
//!   HourOffset                                 -> correctie in uren (mag 0 zijn)
//!   StartEpoch (optioneel)                     -> unix-tijd in seconden; heeft
//!                                                  voorrang en is DST-vrij
//!   ShowSeconds (optioneel, boolean)           -> tweede-teller meenemen in kern
//!
//! LET OP: een watchface krijgt normaal 1x per minuut een update. Wil je een
//! vloeiende seconden-beweging, kijk dan naar partial updates / onPartialUpdate
//! in de Connect IQ 5+ docs (koste extra batterij).

import Toybox.WatchUi;
import Toybox.Graphics;
import Toybox.System;
import Toybox.Math;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Application.Properties;

class StarTimeView extends WatchUi.WatchFace {

    // Palet: houd alle kleuren hier bij elkaar (24-bit, geen ARGB!)
    static const COLOR_BG_RING = 0x0A1931;   // donkerblauw
    static const COLOR_BG_CORE = 0x050E21;   // diep navy kern
    static const COLOR_WINDOW  = 0x14335C;   // leesvenster (vulkleur, geen alpha)
    static const COLOR_GOLD    = 0xC5A059;   // ringen / ster
    static const COLOR_BRIGHT  = 0xFFD700;   // actieve waarde
    static const COLOR_24H     = 0xFFFFFF;
    static const COLOR_1K      = 0xDDDDDD;
    static const COLOR_10K     = 0xFFD700;
    static const COLOR_100K    = 0xF2E6C9;

    static const R_KERN  = 32;   // minuten
    static const R_24H   = 54;
    static const R_1K    = 76;
    static const R_10K   = 98;
    static const R_100K  = 120;  // buitenrand (scherm is 130)

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        // Hier later evt. custom fonts laden via Loader/ResourceManager.
    }

    // ------------------------------------------------------------------
    // Totaal verstreken uren sinds het startmoment.
    // Voorkeur: StartEpoch (unix sec) -> immuun voor DST-wissels.
    // Fallback: StartYear/Month/Day/Hour, geinterpreteerd met de
    // tijdzone-offset van dat moment (afronding tot 1u, verwaarloosbaar
    // tegenover een 100.000u-schaal).
    // ------------------------------------------------------------------
    private function getElapsedHours() as Float {
        var epochProp = Properties.getValue("StartEpoch");
        var nowSec = Time.now().value().toLong();
        var startSec;

        if (epochProp != null) {
            startSec = epochProp.toLong();
        } else {
            var startMoment = Gregorian.moment({
                :year   => Properties.getValue("StartYear") as Number,
                :month  => Properties.getValue("StartMonth") as Number,
                :day    => Properties.getValue("StartDay") as Number,
                :hour   => Properties.getValue("StartHour") as Number,
                :minute => 0,
                :second => 0
            });
            // Gregorian.moment interpreteert de velden als UTC; trek de
            // huidige timezone-offset af om lokale muurtijd te benaderen.
            // (Kleine afwijking bij DST-wissels: max. 1u op 100.000u.)
            var tzOffsetSec = System.getClockTime().timeZoneOffset;
            startSec = startMoment.value().toLong() - (tzOffsetSec * 60);
        }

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

        var clockTime = System.getClockTime();
        var min = clockTime.min;
        var uur24 = clockTime.hour;
        var totalHours = getElapsedHours();

        // --------------------------------------------------------------
        // Achtergrondschijven
        // --------------------------------------------------------------
        dc.setColor(COLOR_BG_RING, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, R_100K + 6);
        dc.setColor(COLOR_BG_CORE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, R_KERN);

        // --------------------------------------------------------------
        // 1. KERN: minuten (0-59). 12 labels per 5 min + minorticks per minuut.
        //    Fix: de oude versie gaf steps=4 door (alleen 0/15/30/45!).
        // --------------------------------------------------------------
        var sec = clockTime.sec;
        var minSmooth = (ShowSeconds() ? min + sec / 60.0f : min);
        var minFrac = minSmooth / 60.0f;
        drawTicks(dc, cx, cy, R_KERN - 4, R_KERN - 1, 60, COLOR_GOLD);
        drawRing(dc, cx, cy, R_KERN - 10, minFrac, 12, 5, LABEL_MIN, COLOR_24H);

        // Centrale ster/diamant
        drawStar(dc, cx, cy);

        // --------------------------------------------------------------
        // 2. SCHIJF 1: 24 uur. 12 labels per 2u + ticks per uur.
        // --------------------------------------------------------------
        var hFrac = (uur24 + min / 60.0f) / 24.0f;
        drawTicks(dc, cx, cy, R_24H - 4, R_24H - 1, 24, COLOR_GOLD);
        drawRing(dc, cx, cy, R_24H - 12, hFrac, 12, 2, LABEL_UUR, COLOR_24H);

        // --------------------------------------------------------------
        // 3. SCHIJF 2: 1.000 uur (0..900, per 100u)
        // --------------------------------------------------------------
        var frac1k = totalHours / 1000.0f;
        drawTicks(dc, cx, cy, R_1K - 4, R_1K - 1, 10, COLOR_GOLD);
        drawRing(dc, cx, cy, R_1K - 12, frac1k, 10, 100, LABEL_K, COLOR_1K);

        // --------------------------------------------------------------
        // 4. SCHIJF 3: 10.000 uur (0..9000, per 1000u)
        // --------------------------------------------------------------
        var frac10k = totalHours / 10000.0f;
        drawTicks(dc, cx, cy, R_10K - 4, R_10K - 1, 10, COLOR_GOLD);
        drawRing(dc, cx, cy, R_10K - 12, frac10k, 10, 1000, LABEL_K, COLOR_10K);

        // --------------------------------------------------------------
        // 5. RAND: 100.000 uur (0..90000, per 10000u)
        // --------------------------------------------------------------
        var frac100k = totalHours / 100000.0f;
        drawTicks(dc, cx, cy, R_100K - 4, R_100K - 1, 10, COLOR_GOLD);
        drawRing(dc, cx, cy, R_100K - 11, frac100k, 10, 10000, LABEL_K, COLOR_100K);

        // --------------------------------------------------------------
        // Gouden scheidsringen
        // --------------------------------------------------------------
        dc.setColor(COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, cy, R_KERN);
        dc.drawCircle(cx, cy, R_24H);
        dc.drawCircle(cx, cy, R_1K);
        dc.drawCircle(cx, cy, R_10K);
        dc.drawCircle(cx, cy, R_100K);

        // --------------------------------------------------------------
        // LOOKING GLASS: leesvenster + rode lijn op 12 uur
        // Fix: setColor() verwacht 24-bit kleuren, geen 0x33FFFFFF-alpha.
        // --------------------------------------------------------------
        var halfW = 15;
        var topY = cy - R_100K - 6;
        var winH = (R_100K - R_KERN) + 10;

        dc.setColor(COLOR_WINDOW, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(cx - halfW, topY, halfW * 2, winH);
        dc.setColor(COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.drawRectangle(cx - halfW, topY, halfW * 2, winH);

        dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(cx, topY - 2, cx, cy - R_KERN + 2);
        dc.setPenWidth(1);
    }

    // ------------------------------------------------------------------
    // Teken een roterende cijferring. De actieve waarde (die onder de
    // rode lijn staat) krijgt de highlight-kleur.
    // ------------------------------------------------------------------
    private function drawRing(dc as Dc, cx as Number, cy as Number, radius as Number, frac as Float, steps as Number, step as Number, labelType as Number, color as Number) as Void {
        // floor i.p.v. round: het cijfer dat nog NIET voltooid is, anders kan
        // de verticale lezing inconsequent worden (bv. "57k" i.p.v. "47k").
        var active = Math.floor(frac * steps) % steps;
        var font = (steps <= 10) ? Graphics.FONT_TINY : Graphics.FONT_XTINY;

        for (var i = 0; i < steps; i++) {
            // Schermcoordinaten: +hoek = met de klok mee. Min baseAngle laat
            // de schijf tegen de klok in draaien; actieve waarde op 12u.
            var angle = (-Math.PI / 2.0) + (i * 2.0 * Math.PI / steps) - (frac * 2.0 * Math.PI);
            var tx = cx + radius * Math.cos(angle);
            var ty = cy + radius * Math.sin(angle);

            var label = formatLabel(i * step, labelType);
            dc.setColor((i == active) ? COLOR_BRIGHT : color, Graphics.COLOR_TRANSPARENT);
            dc.drawText(tx, ty, font, label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    // Minorticks langs een ring (bijv. 60 tikken = elke minuut).
    private function drawTicks(dc as Dc, cx as Number, cy as Number, rIn as Number, rOut as Number, count as Number, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < count; i++) {
            var a = (-Math.PI / 2.0) + (i * 2.0 * Math.PI / count);
            var ca = Math.cos(a);
            var sa = Math.sin(a);
            dc.drawLine(cx + rIn * ca, cy + rIn * sa, cx + rOut * ca, cy + rOut * sa);
        }
    }

    private function drawStar(dc as Dc, cx as Number, cy as Number) as Void {
        dc.setColor(COLOR_GOLD, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [cx, cy - 9], [cx + 4, cy - 3], [cx + 9, cy], [cx + 4, cy + 3],
            [cx, cy + 9], [cx - 4, cy + 3], [cx - 9, cy], [cx - 4, cy - 3]
        ]);
        dc.setColor(COLOR_BRIGHT, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [cx, cy - 5], [cx + 2, cy - 2], [cx + 5, cy], [cx + 2, cy + 2],
            [cx, cy + 5], [cx - 2, cy + 2], [cx - 5, cy], [cx - 2, cy - 2]
        ]);
    }

    private function formatLabel(val as Number, labelType as Number) as String {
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

    private function ShowSeconds() as Boolean {
        var v = Properties.getValue("ShowSeconds");
        return (v != null) ? v as Boolean : false;
    }

    static const LABEL_MIN = 0;
    static const LABEL_UUR = 1;
    static const LABEL_K = 2;
}
