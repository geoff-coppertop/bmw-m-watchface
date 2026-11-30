import Toybox.Lang;

// The M badge's geometry, in the logo's own units. The badge is 99 units tall. The three stripes lean
// 57 units across that height, are 36 wide and start at x = 66, 102 and 138, so they touch; the M
// follows with its left edge on the same lean, touching the third stripe. The badge's left edge (the
// first stripe's foot) is at x = 9 and its right edge (the M) at x = 275. The face badge, the
// launcher icon and the bars on the Activity card all draw from this, so they always match.
// Pure: covered by source/tests/LogoTests.mc.
module Logo {
    const HEIGHT = 99;
    const ORIGIN_X = 9;          // x of the badge's left edge, in logo units
    const WIDTH = 266;           // the whole badge, stripes and M: x = 9 to 275
    const STRIPES_WIDTH = 165;   // the three stripes together: x = 9 to 174
    const STRIPE_W = 36;         // one stripe, measured across
    const LEAN = 57;             // how far a stripe leans over the badge's height

    function stripeTop(i as Number) as Number {
        return i == 0 ? 66 : (i == 1 ? 102 : 138);
    }

    // The four corners of stripe i, with the logo's x = ORIGIN_X at screen x = left, its top at
    // screen y = top, and k pixels per logo unit.
    function stripePoints(i as Number, left as Numeric, top as Numeric, k as Numeric) as Array<[Numeric, Numeric]> {
        var xt = stripeTop(i);
        return [
            [left + (xt - ORIGIN_X) * k, top],
            [left + (xt + STRIPE_W - ORIGIN_X) * k, top],
            [left + (xt + STRIPE_W - LEAN - ORIGIN_X) * k, top + HEIGHT * k],
            [left + (xt - LEAN - ORIGIN_X) * k, top + HEIGHT * k]
        ] as Array<[Numeric, Numeric]>;
    }

    // The outline of the M, placed the same way as stripePoints. Its left edge runs on the stripes'
    // lean and starts where the third stripe ends.
    function mPoints(left as Numeric, top as Numeric, k as Numeric) as Array<[Numeric, Numeric]> {
        var m = [[117, 99], [174, 0], [212.5, 0], [212.5, 40], [237, 0], [275, 0], [275, 99],
                 [239.5, 99], [239.5, 58], [214.5, 99], [181.5, 99], [181.5, 58], [156.5, 99]];
        var out = [] as Array<[Numeric, Numeric]>;
        for (var i = 0; i < m.size(); i++) {
            out.add([left + (m[i][0] - ORIGIN_X) * k, top + m[i][1] * k]);
        }
        return out;
    }
}
