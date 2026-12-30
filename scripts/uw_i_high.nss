/// @file   uw_i_high.nss
/// @brief  Leaping in from high up: whoever holds forward at an edge with deep water below goes in, each in their own way.
///
/// They stay where they were and are drawn on their way down, one glide on each axis for the run-up, the spring and the
/// fall. The movement is an animation of their own body (leap_*, in the model uw_leaps): the swim body goes on under the
/// splash. Included by uw_i_main, before Uw_Tick.

const float UW_HIGH = 2.0;      // the least height over the water for a whole dive
const float UW_LOW = 0.6;       // from here up to UW_HIGH a low one, or a hop; lower banks are for walking in
const float UW_HIGH_FAR = 7.0;  // the furthest the water may begin from the edge
const float UW_HIGH_DEEP = 2.5; // the least depth of water to dive into
const float UW_HIGH_UP = 0.6;   // the spring
const float UW_HIGH_G = 9.8;
const float UW_HIGH_SET = 0.6;   // from the start of a leap_* animation to the spring, standing...
const float UW_HIGH_RUN = 0.35;  // ...and running
const float UW_HIGH_STOP = 0.3;  // from holding a runner to that: a client whose player still runs drops the animation...
const float UW_HIGH_STILL = 0.3; // ...so this much longer for one who hasn't stopped by then
const float UW_HIGH_REST = 0.95; // from the spring to a leap_* animation's last pose
const float UW_HIGH_FAST = 3.0;  // m/s: faster is a run
const float UW_HIGH_BARE = 0.6;  // how long before the edge a runner's cloak goes
const float UW_HIGH_AGE = 1.0;   // the client is told of about one new object a tick, and drops a camera sent to one it hasn't got
const float UW_HIGH_HEAD = 0.5;  // enough of that for a runner: the client hears of the rest on the way down
const float UW_HIGH_STEP = 0.24; // metres between the parts of the camera's rail; High_Halve lays one more between two
const float UW_HIGH_TOLD = 12.0; // how many new objects a second a client is surely told of, the nearest first (some 20 were seen)
const float UW_HIGH_BODY = 0.1;  // when after the spring the camera sets off
const float UW_HIGH_IN = 1.8;    // the fall goes on this far under: out of sight before they are drawn anew
const float UW_HIGH_SINK = 0.4;  // and this much further before the swim body goes on
const float UW_HIGH_LEAN = 72.0; // head first, into the water
const float UW_LOW_LEAN = 30.0;  // the same from a low bank
const float UW_HIGH_HIPS = 0.97; // a standing body's middle over its feet
// A local string on a player, or on the module for everyone who has none: how they leap. "dive" (the default), "ball"
// (a cannonball), "pole" (straight, feet first), "flail" (arms and legs waving), or "none": no leaps and no marks.
const string UW_LEAP = "uw_leap";

#include "uw_i_mark"

void Uw_Cloak(object p, int bOff);

int High_Walkable(int nMaterial) { return Get2DAString("surfacemat", "Walk", nMaterial) == "1"; }

/// Whether v is an edge to dive from, facing fWay. Where they would land is kept on p.
int High_LookAt(object p, vector v, float fWay)
{
    object oArea = GetArea(p);
    vector u = AngleToVector(fWay), w;
    float r, fTop = v.z - Uw_Z(p), z;
    if (fTop < UW_LOW)
        return FALSE;
    for (r = 0.8; r <= UW_HIGH_FAR; r += 0.4)
    {
        w = v + u * r;
        location l = Location(oArea, w, fWay);
        int n = GetSurfaceMaterial(l);
        if (n == UW_WATER)
        {
            // Well clear of the foot of the cliff, where there is room.
            float f = 3.4;
            w = v + u * (r + f);
            while (GetSurfaceMaterial(Location(oArea, w, fWay)) != UW_WATER || Uw_Z(p) - Uw_Bed(oArea, w.x, w.y) < UW_HIGH_DEEP)
            {
                f -= 0.8;
                if (f < 1.0)
                    return FALSE;
                w = v + u * (r + f);
            }
            w.z = GetGroundHeight(Location(oArea, w, fWay));
            SetLocalLocation(p, "uw_land", Location(oArea, w, fWay));
            return TRUE;
        }
        // Ground to walk on ahead, or a wall: no edge.
        z = GetGroundHeight(l);
        if (z > v.z + 0.6 || (z > v.z - 1.0 && High_Walkable(n)))
            return FALSE;
    }
    return FALSE;
}

/// Whether p, facing fWay, stands at an edge to dive from.
int High_Look(object p, float fWay) { return High_LookAt(p, GetPosition(p), fWay); }

/// The glides of one part of the arc, from where they are: height over the ground they stand on, and way out.
void High_Glide(object p, float z0, float z1, float y0, float y1, int nCurve, float n)
{
    if (n <= 0.0)
        return;
    SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Y, y0);
    SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Y, y1, OBJECT_VISUAL_TRANSFORM_LERP_LINEAR, n);
    SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, z0);
    SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, z1, nCurve, n);
}

/// Feet first?
int High_Feet(string sLeap) { return sLeap == "ball" || sLeap == "pole" || sLeap == "flail" || sLeap == "hop"; }

float High_Lean(string sLeap) { return High_Feet(sLeap) ? 0.0 : sLeap == "race" ? UW_LOW_LEAN : UW_HIGH_LEAN; }

/// How p likes to leap: see UW_LEAP.
string High_Style(object p)
{
    string s = GetLocalString(p, UW_LEAP);
    return s == "" ? GetLocalString(GetModule(), UW_LEAP) : s;
}

/// The animation of p's way in. A dive has one from a run and one from standing.
string High_Leaping(object p, int bRun)
{
    string s = High_Style(p);
    if (GetPosition(p).z - Uw_Z(p) < UW_HIGH) // no time for the others
        return bRun && !High_Feet(s) ? "race" : "hop";
    return s == "ball" || s == "pole" || s == "flail" ? s : bRun ? "swan" : "dive";
}

/// The letter of p's build in appearance.2da.
string High_Race(object p) { return Get2DAString("appearance", "RACE", GetAppearanceType(p)); }

/// Half-orcs and the short races have their own versions.
string High_Build(object p)
{
    string s = High_Race(p);
    return s == "O" ? "_O" : s == "D" || s == "G" || s == "A" ? "_S" : "";
}

/// How far the animation itself takes the hips before a running spring.
float High_Stride(object p)
{
    string s = High_Build(p);
    return s == "_S" ? 0.35 : High_Race(p) == "E" ? 0.49 : 0.55;
}

/// Plays it. As a play-once animation: from a run the client skips the start of a looping one. It holds its last pose for
/// two seconds, and High_Rest takes over from that: the rest of the flight in pause1 showed for a moment at the start.
void High_Play(object p, string sLeap)
{
    ReplaceObjectAnimation(p, "salute", "leap_" + sLeap + High_Build(p));
    ReplaceObjectAnimation(p, "getmid", "leap_" + sLeap + "_lp" + High_Build(p));
    ReplaceObjectAnimation(p, "getmidlp", "leap_" + sLeap + "_lp" + High_Build(p));
    PlayAnimation(ANIMATION_FIREFORGET_SALUTE);
}

void High_Rest() { PlayAnimation(ANIMATION_LOOPING_GET_MID, 1.0, 8.0); }

/// Keeps p's own feet still, or lets them go.
void High_Hold(object p, int bOn)
{
    effect e = GetFirstEffect(p);
    while (GetIsEffectValid(e))
    {
        if (GetEffectTag(e) == "uw_hold")
            RemoveEffect(p, e);
        e = GetNextEffect(p);
    }
    if (bOn)
        ApplyEffectToObject(DURATION_TYPE_TEMPORARY, TagEffect(SupernaturalEffect(EffectCutsceneImmobilize()), "uw_hold"), p, 8.0);
}

object High_Rail(object p, int i) { return GetLocalObject(p, "uw_rail" + IntToString(i)); }

/// The camera's own ground: the rail while it is on it, else p's.
void High_Height(object p, float f)
{
    object o = GetLocalObject(p, "uw_cam");
    Uw_S(p, "camh", f);
    Uw_S(p, "camz", GetPosition(p).z + f);
    if (GetIsObjectValid(o))
        f += GetPosition(p).z - GetPosition(o).z;
    SetCameraHeight(p, f == 0.0 ? 0.001 : f); // 0.0 means the client's own
}

void High_Unlay(object p)
{
    int i;
    for (i = GetLocalInt(p, "uw_rails"); i >= 0; i--)
    {
        DestroyObject(High_Rail(p, i), 0.5);
        DeleteLocalObject(p, "uw_rail" + IntToString(i));
    }
    DeleteLocalInt(p, "uw_rails");
    Uw_S(p, "railh", 0.0);
    DestroyObject(GetLocalObject(p, "uw_sill"), 0.5);
}

/// A part of the camera's rail. Nobody else hears of it: two who leap together would wait for each other's.
void High_Part(object p, int i, vector v)
{
    object o = CreateObject(OBJECT_TYPE_PLACEABLE, "plc_invisobj", Location(GetArea(p), v, 0.0));
    NWNX_Visibility_SetVisibilityOverride(OBJECT_INVALID, o, NWNX_VISIBILITY_HIDDEN);
    NWNX_Visibility_SetVisibilityOverride(p, o, NWNX_VISIBILITY_VISIBLE);
    SetLocalObject(p, "uw_rail" + IntToString(i), o);
}

/// The odd parts, once the client has heard of the even ones: with both at once it may hear of the far ones too late.
void High_Halve(object p)
{
    int i, n = GetLocalInt(p, "uw_rails");
    for (i = 1; i < n; i += 2)
    {
        vector a = GetPosition(High_Rail(p, i - 1)), b = GetPosition(High_Rail(p, i + 1));
        High_Part(p, i, Vector((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, (a.z + b.z) / 2.0));
    }
    Uw_S(p, "railh", Uw_F(p, "raila"));
}

/// The flight's two parts, up and down, for a fall of f.
float High_Up() { return sqrt(2.0 * UW_HIGH_UP / UW_HIGH_G); }
float High_Down(float f) { return sqrt(2.0 * (f + UW_HIGH_IN + UW_HIGH_UP) / UW_HIGH_G); }

/// How high over the edge the client draws the body s seconds after the leap.
float High_At(float s, float fDrop)
{
    float k = s - 0.1, n1 = High_Up(), h = k - n1;
    if (k < 0.0)
        return 0.0;
    h = UW_HIGH_UP - 0.5 * UW_HIGH_G * h * h;
    return h < -fDrop ? -fDrop : h;
}

/// Where p will land: in the ring they see, whichever way they came the last steps.
vector High_Ring(object p)
{
    object o = GetLocalObject(p, "uw_ring");
    vector w = GetPositionFromLocation(GetLocalLocation(p, "uw_land")),
           v = GetPosition(o) + Vector(GetLocalFloat(o, "x"), GetLocalFloat(o, "y")); // Mark_Watch slides it
    if (GetIsObjectValid(o) && VectorMagnitude(Vector(v.x - w.x, v.y - w.y)) < 2.0)
    {
        w = Vector(v.x, v.y, w.z);
        SetLocalLocation(p, "uw_land", Location(GetArea(p), w, GetFacing(p)));
    }
    return w;
}

/// The camera's rail from the edge at v out to uw_land, unless it lies there already. Each piece hangs where the camera
/// stands at the client's own height over it when its turn comes: a client may draw a frame between the two messages.
void High_Lay(object p, vector v)
{
    float fDrop = v.z - (Uw_Z(p) - UW_NECK), f = 0.75 * (High_Up() + High_Down(fDrop)) - UW_HIGH_BODY;
    vector w = High_Ring(p), a = GetPosition(High_Rail(p, 0)),
           b = GetPosition(High_Rail(p, GetLocalInt(p, "uw_rails"))), u = Vector(w.x - v.x, w.y - v.y);
    if (GetLocalInt(p, "uw_rails") && VectorMagnitude(Vector(a.x - v.x, a.y - v.y)) < 0.6 && VectorMagnitude(Vector(b.x - w.x, b.y - w.y)) < 1.0)
    {
        SetLocalLocation(p, "uw_land", Location(GetArea(p), Vector(b.x, b.y, w.z), GetFacing(p)));
        return;
    }
    High_Unlay(p);
    int i, n = 2 * (FloatToInt(VectorMagnitude(u) / UW_HIGH_STEP) + 1);
    for (i = 0; i <= n; i += 2)
        High_Part(p, i, Vector(v.x + u.x * i / n, v.y + u.y * i / n,
                               v.z + High_At(UW_HIGH_BODY + f * (0.5 - sin(asin(1.0 - 2.0 * i / n) / 3.0)), fDrop)));
    SetLocalInt(p, "uw_rails", n);
    // Where p will stand: the camera waits there, at p's own height over it, for the client to hear of the jump.
    w.z = GetGroundHeight(Location(GetArea(p), w, 0.0));
    SetLocalObject(p, "uw_sill", CreateObject(OBJECT_TYPE_PLACEABLE, "plc_invisobj", Location(GetArea(p), w, 0.0)));
    Uw_S(p, "raila", 0.0);
}

/// Whether p, going on fWay, comes to an edge within fFar: it is kept on p as uw_brink, and the landing as uw_land.
int High_Edge(object p, float fWay, float fFar)
{
    vector v = GetPosition(p), u = AngleToVector(fWay), w, e;
    int bEdge;
    float r;
    if (v.z - Uw_Z(p) < UW_LOW || GetIsInCombat(p))
        return FALSE;
    for (; r < fFar; r += 0.4)
    {
        w = v + u * r;
        location l = Location(GetArea(p), w, 0.0);
        if (r > 0.0 && !High_Walkable(GetSurfaceMaterial(l)))
            break;
        w.z = GetGroundHeight(l);
        if (High_LookAt(p, w, fWay))
        {
            bEdge = TRUE;
            e = w;
        }
    }
    if (bEdge)
    {
        // To the last tenth: a brink that jumps about under a runner has the rail laid again and again.
        for (r = 0.1; r < 0.35; r += 0.1)
        {
            w = e + u * 0.1;
            location l = Location(GetArea(p), w, 0.0);
            w.z = GetGroundHeight(l);
            if (!High_Walkable(GetSurfaceMaterial(l)) || w.z < e.z - 0.2)
                break;
            e = w;
        }
        High_LookAt(p, e, fWay);
        SetLocalLocation(p, "uw_brink", Location(GetArea(p), e, fWay));
    }
    return bEdge;
}

/// Lays the rail before it is needed: where p, going on this way, comes to an edge within a second or so.
void High_Ahead(object p, float dt)
{
    Uw_S(p, "raila", Uw_F(p, "raila") + dt);
    if (GetLocalInt(p, "uw_rails") && Uw_F(p, "railh") == 0.0 && Uw_F(p, "raila") > 2.0)
        High_Halve(p);
    // From further off for a runner: the client is told of it bit by bit.
    if (High_Edge(p, GetFacing(p), Uw_F(p, "wh") > UW_HIGH_FAST ? 15.0 : 9.0))
    {
        // A runner leaps from a stride before it. The same for a walker still on the way: a rail that follows the speed is laid
        // again and again, more new objects than a client keeps up with.
        vector e = GetPositionFromLocation(GetLocalLocation(p, "uw_brink")), v = GetPosition(p);
        float d = VectorMagnitude(Vector(e.x - v.x, e.y - v.y)), f = High_Stride(p) + 0.2;
        e = d < f ? v : e - AngleToVector(GetFacing(p)) * f;
        High_Lay(p, e);
        Uw_S(p, "railt", 0.0);
    }
    else if (GetLocalInt(p, "uw_rails"))
    {
        Uw_S(p, "railt", Uw_F(p, "railt") + dt);
        if (Uw_F(p, "railt") > 2.0)
            High_Unlay(p);
    }
}

/// Gives the camera back to p, f over where they are now.
void High_Eye(object p, float f)
{
    if (!GetIsObjectValid(GetLocalObject(p, "uw_cam")))
        return;
    DeleteLocalObject(p, "uw_cam");
    AttachCamera(p, p); // puts the height back too
    High_Height(p, f);
}

void High_Off(object p)
{
    High_Eye(p, Uw_F(p, "camh"));
    High_Unlay(p);
    DeleteLocalInt(p, "uw_fly");
    DeleteLocalInt(p, "uw_splash");
    DeleteLocalInt(p, "uw_fall");
    DeleteLocalInt(p, "uw_rest");
    ReplaceObjectAnimation(p, "getmid", "getmid");
    ReplaceObjectAnimation(p, "getmidlp", "getmidlp");
    ReplaceObjectAnimation(p, "salute", "salute"); // by its name: an empty one was seen not to reach every client
    High_Hold(p, FALSE);
    SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Y, 0.001);
    Uw_S(p, "cat", 0.0);
}

/// How far they glide, ahead and to the side, from where they really stand.
void High_Aim(object p)
{
    vector v = GetPosition(p), w = GetPositionFromLocation(GetLocalLocation(p, "uw_land")), u = Vector(w.x - v.x, w.y - v.y);
    float a = VectorToAngle(u) - GetFacing(p), r = VectorMagnitude(u);
    Uw_S(p, "fr", r * cos(a));
    Uw_S(p, "fx", -r * sin(a));
}

/// bRun: a stride before it, on the run; else standing at it. The client draws a creature that is put elsewhere anew, which takes it up to 0.4 s, and tells the camera
/// at once: so the camera gets a rail of its own out to the water, and p only goes there under the splash.
void High_Leap(object p, int bRun)
{
    vector v = GetPosition(p);
    if (bRun) // still coming: the rail lies ready
        v = GetPosition(High_Rail(p, 0));
    else
        High_Lay(p, v);
    vector w = High_Ring(p);
    vector u = Vector(w.x - v.x, w.y - v.y);
    float r = VectorMagnitude(u), fDrop = v.z - (Uw_Z(p) - UW_NECK);
    ClearAllActions(TRUE);
    Uw_Cloak(p, TRUE);
    if (!bRun) // turned, a client whose player still runs drops the animation too: High_Aim makes up for it
        SetFacing(VectorToAngle(u));
    // A client that holds a key goes on telling where its player walks, and would pull them back out of the water.
    High_Hold(p, TRUE);
    SetLocalInt(p, "uw_fly", 1);
    DeleteLocalInt(p, "uw_strip");
    Uw_S(p, "fd", fDrop);
    // Only the standing dive is made for a start with both feet: the others take their stride from standing too.
    string sWay = High_Leaping(p, bRun);
    int bStep = sWay != "dive";
    Uw_S(p, "fo", bStep ? High_Stride(p) : High_Build(p) == "_S" ? 0.21 : 0.32);
    SetLocalString(p, "uw_way", sWay);
    // The splash is heard from here: p's own place is the edge until after it, too far from the camera. Made now, as a client
    // hears nothing from an object it was only just told of.
    object oEar = CreateObject(OBJECT_TYPE_PLACEABLE, "plc_invisobj", Location(GetArea(p), Vector(w.x, w.y, Uw_Z(p)), 0.0));
    SetUseableFlag(oEar, FALSE);
    SetLocalObject(p, "uw_ear", oEar);
    DestroyObject(oEar, 12.0);
    Uw_S(p, "ageat", Uw_F(p, "raila"));
    Uw_S(p, "f1", High_Up());
    Uw_S(p, "f2", High_Down(fDrop));
    // Over the edge, to look down after them: from behind it the cliff would be in the way.
    SetCameraFlags(p, CAMERA_FLAG_DISABLE_COLLISION);
    SetCameraLimits(p, 1.0, 89.0);
    // As far behind the way down as the cliff leaves room for: in the rock the client draws nothing.
    float fRoom = Uw_RoomAt(GetArea(p), w, GetFacing(p), Uw_Z(p) + 0.5, 0, 1.7);
    SetCameraFacing(GetFacing(p), 5.5, asin(Uw_Mid(fRoom / 5.5, 0.05, 0.31)), CAMERA_TRANSITION_TYPE_VERY_FAST);
    Uw_Seen(p, 5.5, asin(Uw_Mid(fRoom / 5.5, 0.05, 0.31)));
    float fWait = UW_HIGH_AGE - Uw_F(p, "raila"), fSet = bStep ? UW_HIGH_RUN : UW_HIGH_SET;
    fWait = bRun ? fSet + UW_HIGH_STOP : fWait > fSet ? fWait : fSet;
    Uw_S(p, "fs", -fWait);
    Uw_S(p, "fset", fSet);
    Uw_S(p, "fw", bRun ? UW_HIGH_STILL : 0.0);
    // From a low bank they are in well before the end of their way: the ring comes to meet them.
    float fBack, n = High_Up() + High_Down(fDrop);
    if (v.z - Uw_Z(p) < UW_HIGH)
    {
        fBack = (r - Uw_F(p, "fo")) * (1.0 - (High_Up() + sqrt(2.0 * (fDrop - UW_NECK + UW_HIGH_UP) / UW_HIGH_G)) / n) - 0.8;
        object o = GetLocalObject(p, "uw_ring");
        Mark_Glide(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_X, GetLocalFloat(o, "x") - u.x / r * fBack, 0.5);
        Mark_Glide(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Y, GetLocalFloat(o, "y") - u.y / r * fBack, 0.5);
    }
    Uw_S(p, "fback", fBack);
    Mark_Leap(p, (bRun ? fWait : fSet) + High_Up() + High_Down(fDrop));
}

/// Into the water, for the client to draw anew there. Still in their own body and in the leap's last pose: High_Under.
void High_Land(object p)
{
    ClearAllActions(TRUE);
    NWNX_Object_SetPosition(p, GetPositionFromLocation(GetLocalLocation(p, "uw_land")));
}

/// In the air: each glide once, and the camera all the way. s: seconds since the feet left the ground.
void High_Frame(object p, float dt, float t)
{
    float s = Uw_F(p, "fs") + dt, n1 = Uw_F(p, "f1"), n2 = Uw_F(p, "f2"), n = n1 + n2, r = Uw_F(p, "fr"), fDrop = Uw_F(p, "fd"), fo = Uw_F(p, "fo");
    Uw_S(p, "raila", Uw_F(p, "raila") + dt);
    int nPart = GetLocalInt(p, "uw_fly"), bBall = GetLocalString(p, "uw_way") == "ball";
    if (nPart == 1)
    {
        vector v = GetPosition(p);
        float m = fabs(v.x - Uw_F(p, "wx")) + fabs(v.y - Uw_F(p, "wy")), w = Uw_F(p, "fw");
        Uw_S(p, "wx", v.x);
        Uw_S(p, "wy", v.y);
        m = m > 0.05 ? 0.0 : Uw_F(p, "fm") + dt; // since the server last heard of a step
        Uw_S(p, "fm", m);
        if (m < 0.15 && w > 0.0 && s >= -Uw_F(p, "fset"))
        {
            Uw_S(p, "fw", w - dt);
            s -= dt;
        }
    }
    Uw_S(p, "fs", s);
    if (nPart == 1 && s >= -Uw_F(p, "fset"))
    {
        SetLocalInt(p, "uw_fly", 2);
        High_Play(p, GetLocalString(p, "uw_way"));
    }
    else if (nPart == 2 && s >= 0.0)
    {
        SetLocalInt(p, "uw_fly", 3);
        High_Aim(p);
        r = Uw_F(p, "fr");
        UwFx_Sound(p, "uwf_leap");
        High_Glide(p, 0.0, UW_HIGH_UP, 0.0, (r - fo) * n1 / n, OBJECT_VISUAL_TRANSFORM_LERP_EASE_OUT, n1);
        SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_X, 0.001);
        SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_X, Uw_F(p, "fx"), OBJECT_VISUAL_TRANSFORM_LERP_LINEAR, n);
    }
    else if (nPart == 3 && s >= n1 && !GetLocalInt(p, "uw_fall"))
    {
        SetLocalInt(p, "uw_fall", TRUE);
        High_Glide(p, UW_HIGH_UP, -fDrop - UW_HIGH_IN, (r - fo) * n1 / n, r - fo, OBJECT_VISUAL_TRANSFORM_LERP_QUADRATIC, n2);
    }
    if (nPart == 3 && s >= (GetLocalString(p, "uw_way") == "race" ? UW_HIGH_REST - 0.5 : UW_HIGH_REST) && !GetLocalInt(p, "uw_rest"))
    {
        SetLocalInt(p, "uw_rest", TRUE);
        High_Rest();
    }
    // The camera, as late as the client draws.
    if (s >= UW_HIGH_BODY)
    {
        float q = Uw_Mid((s - UW_HIGH_BODY) / (0.75 * n - UW_HIGH_BODY), 0.0, 1.0);
        int i = FloatToInt(q * q * (3.0 - 2.0 * q) * GetLocalInt(p, "uw_rails") + 0.5);
        // An odd part is passed over while the client may not have heard of it.
        if (i % 2 && (Uw_F(p, "railh") == 0.0 || i / 2 + 1 > FloatToInt((Uw_F(p, "raila") - Uw_F(p, "railh") - 0.4) * UW_HIGH_TOLD)))
            i--;
        object o = High_Rail(p, i);
        if (o != GetLocalObject(p, "uw_cam")) // only then: it stops a camera on its way in
        {
            AttachCamera(p, o);
            SetLocalObject(p, "uw_cam", o);
        }
    }
    if (s > -0.05)
        High_Height(p, UW_WALKER + High_At(s, fDrop));
    if (nPart == 3 && s - (bBall ? 0.07 : GetLocalString(p, "uw_way") == "race" ? 0.22 : 0.12) >= n1 + sqrt(2.0 * (fDrop - UW_NECK + UW_HIGH_UP + (bBall ? 0.5 : 0.0)) / UW_HIGH_G) && !GetLocalInt(p, "uw_splash"))
    {
        SetLocalInt(p, "uw_splash", TRUE);
        vector w = GetPositionFromLocation(GetLocalLocation(p, "uw_land")) - AngleToVector(GetFacing(p)) * Uw_F(p, "fback");
        // A cannonball throws up twice as much.
        ApplyEffectAtLocation(DURATION_TYPE_INSTANT, EffectVisualEffect(UW_FX_FIRST + UW_FX_SPLASH_LARGE, FALSE, bBall ? 2.0 : 1.0),
                              Location(GetArea(p), Vector(w.x, w.y, Uw_Z(p)), 0.0));
        UwFx_Sound(GetLocalObject(p, "uw_ear"), bBall ? "uwf_ball" : High_Feet(GetLocalString(p, "uw_way")) ? "uwf_feet" : "uwf_dive");
        DelayCommand(0.65, UwFx_Sound(p, "uwf_plunge")); // the water closes over them
        Mark_Splash(p);
    }
    if (s - 0.1 >= n)
    {
        SetLocalInt(p, "uw_fly", 4);
        object o = GetLocalObject(p, "uw_sill");
        if (GetIsObjectValid(o))
        {
            AttachCamera(p, o);
            SetLocalObject(p, "uw_cam", o);
            High_Height(p, Uw_F(p, "camh"));
        }
        Uw_S(p, "fs", 0.0);
        AssignCommand(p, High_Land(p));
    }
}

/// Told to go, but not there yet: told again, and after some seconds left on the edge as they were.
void High_Wait(object p, float dt)
{
    float s = Uw_F(p, "fs") + dt;
    Uw_S(p, "fs", s);
    if (s > 3.0)
    {
        Uw_Clear(p);
        Uw_Legs(p);
    }
    else if (FloatToInt(s / 0.3) != FloatToInt((s - dt) / 0.3))
        AssignCommand(p, High_Land(p));
}

/// The swim body's animations. Set afresh each time: the new body forgets them.
void High_Pose(object p)
{
    DeleteLocalString(p, UW_POSE);
    string s = GetLocalString(p, "uw_pose");
    UwPose_Set(p, s);
    // The client plays the leap's last pose on, whatever the body: it is the swimmer's now.
    s = s == "tread" ? "dv_idle" : "dv_" + s;
    ReplaceObjectAnimation(p, "salute", s);
    ReplaceObjectAnimation(p, "getmid", s);
    ReplaceObjectAnimation(p, "getmidlp", s);
}

/// In the water, but the client hears where creatures are only five times a second. The camera stays on the rail until it
/// surely knows (sooner, it shows the clifftop again), then goes to p, and only then does the new body come, which would
/// pull it there by itself. TRUE when all that is done.
int High_Under(object p, float dt)
{
    float s = Uw_F(p, "fu"), z = Uw_Lift(p, -UW_HIGH_IN, Vector());
    if (s == 0.0)
    {
        SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_X, 0.001);
        SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Y, 0.001);
        Uw_S(p, "camw", Uw_F(p, "camz"));
        // The jump stands them up, whatever they are told to play: a diver is turned over, feet above.
        float a = High_Lean(GetLocalString(p, "uw_way"));
        if (a > 0.0)
        {
            SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_ROTATE_Y, -90.0 - a);
            z += UW_HIGH_HIPS * (1.0 - cos(90.0 + a));
        }
        SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, z);
        SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, z - UW_HIGH_SINK, OBJECT_VISUAL_TRANSFORM_LERP_EASE_OUT, 0.4);
    }
    else if (s >= 0.3)
        High_Eye(p, Uw_F(p, "camz") - GetPosition(p).z);
    // The jump puts the client's own height back when it hears of it.
    High_Height(p, Uw_F(p, "camw") - GetPosition(p).z);
    Uw_S(p, "fu", s + dt);
    if (s < 0.4)
        return FALSE;
    Uw_S(p, "fu", 0.0);
    return TRUE;
}

/// In: on from here as any dive, with much of the fall's speed.
void High_In(object p, float t)
{
    float fLean = High_Lean(GetLocalString(p, "uw_way")), n2 = Uw_F(p, "f2"), z = Uw_Lift(p, -UW_HIGH_IN - UW_HIGH_SINK, Vector()) + UW_BELLY * (1.0 - cos(fLean));
    SetLocalString(p, "uw_pose", fLean > 60.0 ? "down" : fLean > 0.0 ? "swim" : "tread");
    SetLocalInt(p, "uw_fly", 5);
    High_Hold(p, FALSE); // held any longer, someone who holds the key lies there stiff: the client starts nothing new
    SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Y, 0.001);
    // A new body stands for a moment before it takes up its pose: from turned over it goes to the lean in that time.
    int bOver = fLean > 0.0;
    float fOver = bOver ? 1.4 : 0.0; // more, and Uw_Frame takes it for a jump
    SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, z + fOver);
    Uw_S(p, "d", -UW_HIGH_IN - UW_HIGH_SINK);
    Uw_S(p, "low", Uw_Deepest(GetArea(p), GetPosition(p)));
    Uw_S(p, "vz", -Uw_Mid(UW_HIGH_G * n2 * 0.5, 2.0, 6.0));
    Uw_S(p, "za", z + fOver);
    Uw_S(p, "zb", z + fOver);
    string s = "l,lt,la,lb,";
    while (s != "")
    {
        int k = FindSubString(s, ",");
        Uw_S(p, GetStringLeft(s, k), fLean);
        s = GetSubString(s, k + 1, 99);
    }
    if (bOver)
    {
        Uw_S(p, "la", fLean + 90.0);
        Uw_S(p, "lb", fLean + 90.0);
    }
    Uw_S(p, "gn", 0.0);
    // The camera goes on from the height the fall left it at.
    z = Uw_F(p, "camz") - GetPosition(p).z - Uw_F(p, "h0") - Uw_Lift(p, 0.0, Vector());
    Uw_S(p, "cz", z > 0.0 ? z : z / (1.0 + Uw_F(p, "h0") * 0.5));
    Uw_S(p, "hold", 0.0);
    Uw_S(p, "poset", t + 0.6);
    SetLocalInt(p, "uw_new", TRUE);
    SetLocalInt(p, "uw_look", TRUE);
    float r = Uw_Room(p, 9.0);
    Uw_S(p, "room", r);
    // Back behind them only as far as the cliff they came from leaves room for.
    n2 = Uw_Mid(r, 3.5, 6.0);
    SetCameraFacing(GetFacing(p), n2, Uw_Mid(asin(Uw_Mid(r / n2, 0.0, 1.0)), 12.0, 76.0), CAMERA_TRANSITION_TYPE_VERY_FAST);
    Uw_Seen(p, n2, Uw_Mid(asin(Uw_Mid(r / n2, 0.0, 1.0)), 12.0, 76.0));
    High_Pose(p);
    AssignCommand(p, PlayAnimation(ANIMATION_FIREFORGET_SALUTE)); // starts at once; a new standing pose would wait
    DelayCommand(0.1, High_Pose(p));
    DelayCommand(0.3, High_Pose(p));
    DelayCommand(0.9, High_Off(p));
}

/// Whether p holds forward. Without our Events patch the server isn't told: then who runs ahead without having clicked.
int High_Forward(object p, float x, float y, float h)
{
    if (GetLocalInt(GetModule(), "uw_drive"))
        return GetLocalInt(p, "uw_keys") & 1;
    return h > UW_HIGH_FAST && GetCurrentAction(p) == ACTION_INVALID && cos(VectorToAngle(Vector(x, y)) - GetFacing(p)) > 0.8;
}

/// On land, ten times a second: forward held against an edge for two looks running, or a run up to it.
void High_Watch(object p, float dt)
{
    if (High_Style(p) == "none")
    {
        Mark_Clear(p);
        return;
    }
    vector v = GetPosition(p);
    float x = v.x - Uw_F(p, "wx"), y = v.y - Uw_F(p, "wy"), h = Uw_F(p, "wh");
    h += (Uw_Mid(sqrt(x * x + y * y) / dt, 0.0, 6.0) - h) * 0.35; // the server hears where a runner is by fits and starts
    int bAhead = High_Forward(p, x, y, h);
    Uw_S(p, "wx", v.x);
    Uw_S(p, "wy", v.y);
    Uw_S(p, "wh", h);
    Mark_Watch(p);
    High_Ahead(p, dt);
    // On the run: from here the last stride takes them to the edge.
    if (h > UW_HIGH_FAST && bAhead && GetLocalInt(p, "uw_rails") && Uw_F(p, "railt") == 0.0 &&
        Uw_F(p, "raila") >= UW_HIGH_HEAD && !GetIsInCombat(p) && !GetIsDead(p))
    {
        vector e = GetPositionFromLocation(GetLocalLocation(p, "uw_brink"));
        float d = sqrt((e.x - v.x) * (e.x - v.x) + (e.y - v.y) * (e.y - v.y));
        // Off before the leap: a changed look sets the camera back to a standing one's height, a jerk in mid-air.
        if (d < High_Stride(p) + h * UW_HIGH_BARE)
        {
            SetLocalInt(p, "uw_strip", TRUE);
            Uw_Cloak(p, TRUE);
            Uw_S(p, "bare", 0.0);
        }
        if (d < High_Stride(p) + h * 0.25)
        {
            AssignCommand(p, High_Leap(p, TRUE));
            return;
        }
    }
    if (GetLocalInt(p, "uw_strip"))
    {
        Uw_S(p, "bare", Uw_F(p, "bare") + dt);
        if (Uw_F(p, "bare") > 1.5) // they thought better of it
            Uw_Cloak(p, FALSE);
    }
    if (!bAhead || h > 1.5 || GetIsInCombat(p) || GetIsDead(p) || !High_Look(p, GetFacing(p)))
    {
        DeleteLocalInt(p, "uw_edge");
        return;
    }
    int n = GetLocalInt(p, "uw_edge") + 1;
    SetLocalInt(p, "uw_edge", n);
    if (n < 2)
        return;
    DeleteLocalInt(p, "uw_edge");
    High_Look(p, GetFacing(p));
    AssignCommand(p, High_Leap(p, FALSE));
}
