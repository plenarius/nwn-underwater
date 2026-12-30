/// @file   uw_i_main.nss
/// @brief  Diving: swimmers drawn at a depth over a floor laid deep under them.
///
/// The swim walkmesh is a smooth floor under the drawn sea bed with a ramp at the shore, so nothing lies between a click
/// and a creature. Everyone stands on it and is drawn UW_NECK under the surface, less their depth (0.0 or negative).
///
/// A player's depth is moved, not eased: held keys (or a fight) ask for a speed, the body follows it with weight, and
/// the surface and the bed brake it. Uw_Think decides ten times a second; Uw_Frame, small, moves the body and the
/// camera forty times. The client doesn't smooth its camera at all, and starts a glide at the value it is told, late by
/// up to 0.2 s (its object updates): so every glide is set anew each frame, from the place the body has just then.

#include "nwnx_creature"
#include "nwnx_events"
#include "nwnx_object"
#include "nwnx_visibility"
#include "uw_i_fx"
#include "uw_i_pose"
const float UW_TICK = 0.1;
const float UW_FRAME = 0.025;
const float UW_GLIDE = 0.25;     // each glide's length: a little over the client's 0.2 s between updates
const float UW_LAG = 0.05;       // the floor under a moving swimmer is taken this far ahead of the server: too far, and they
                                 // ride high out to sea and low back in. With the keys the client moves its own player,
const float UW_LAG_CLICK = -0.32; // after a click it follows the server, a good deal later
const float UW_EASE = 0.426;     // 1 - e^(-UW_GLIDE / UW_WEIGHT), and so for the brake
const float UW_TURN = 0.3;       // seconds for the body to come most of the way to its new lean
const float UW_TRAIL = 0.22;     // seconds the camera is behind the body
const int UW_PAST = 8;            // places kept, one for each UW_TICK: more than the longest lag
const float UW_WALKER = 1.5;     // the client's own camera height over anyone on land
const float UW_BELLY = 0.65;     // a level swimmer's middle over the feet's place, which a lean turns about

float Uw_F(object o, string s) { return GetLocalFloat(o, "uw_" + s); }
void Uw_S(object o, string s, float f) { SetLocalFloat(o, "uw_" + s, f); }
float Uw_Mid(float f, float fMin, float fMax) { return f < fMin ? fMin : f > fMax ? fMax : f; }

/// For a loop's first line: TRUE when the server's scripts were changed since o's loop began. The new ones have gone on with it
/// then (uw_next), and this one ends. Whoever changes scripts while the server runs adds 1 to the module's local int
/// scripts_changed (docs/install.md); without that nothing ever happens here. A loop's changed arguments must still be read by uw_next.
int Uw_Newer(string sLoop, object o, int nClock, int i = 0, float t = 0.0, object oHome = OBJECT_INVALID)
{
    if (GetLocalInt(o, "uw_code") == GetLocalInt(GetModule(), "scripts_changed"))
        return FALSE;
    SetScriptParam("loop", sLoop);
    SetScriptParam("o", ObjectToString(o));
    SetScriptParam("clock", IntToString(nClock));
    SetScriptParam("i", IntToString(i));
    SetScriptParam("t", FloatToString(t, 0, 4));
    SetScriptParam("home", ObjectToString(oHome));
    ExecuteScript("uw_next", OBJECT_SELF);
    return TRUE;
}

/// The surface where o is.
float Uw_Z(object o) { return GetLocalFloat(GetArea(o), "uw_surface"); }

/// Whether o's area is one to dive in.
int Uw_IsArea(object oArea) { return GetLocalInt(oArea, "uw_area"); }

/// Whether o is over the swim floor.
int Uw_OnWater(object o) { return GetSurfaceMaterial(GetLocation(o)) == UW_WATER; }

void Uw_Rate(object p, float f) { NWNX_Creature_SetMovementRateFactorModifier(p, f); }

/// The bed's height at a place, solid things on it too, sloping from cell to cell.
float Uw_Bed(object oArea, float x, float y)
{
    int nCols = GetLocalInt(oArea, "uw_cols"), nRows = GetLocalInt(oArea, "uw_rows");
    float fCell = GetLocalFloat(oArea, "uw_cell"), z = GetLocalFloat(oArea, "uw_surface");
    if (fCell <= 0.0)
        return 99.0;
    // Past the area's edge the bed goes on as it was there: land would send whoever swims at the edge up.
    float u = Uw_Mid(x / fCell - 0.5, 0.0, nCols - 1.001), v = Uw_Mid(y / fCell - 0.5, 0.0, nRows - 1.001);
    int i = FloatToInt(u), j = FloatToInt(v);
    u -= i;
    v -= j;
    string s = GetSubString(GetLocalString(oArea, "uw_bed_" + IntToString(j)), i * 4, 8),
           t = GetSubString(GetLocalString(oArea, "uw_bed_" + IntToString(j + 1)), i * 4, 8);
    float a = StringToInt(GetStringLeft(s, 4)) / 10.0, b = StringToInt(GetStringRight(s, 4)) / 10.0,
          c = StringToInt(GetStringLeft(t, 4)) / 10.0, d = StringToInt(GetStringRight(t, 4)) / 10.0;
    // A rock through the surface has walls, not slopes: its neighbours keep their own depth.
    float fHere = v < 0.5 ? (u < 0.5 ? a : b) : (u < 0.5 ? c : d);
    if (fHere < z)
    {
        a = a > z ? fHere : a;
        b = b > z ? fHere : b;
        c = c > z ? fHere : c;
        d = d > z ? fHere : d;
    }
    return (a + (b - a) * u) * (1.0 - v) + (c + (d - c) * u) * v;
}

/// The deepest depth at a place (0.0 or less).
float Uw_Deepest(object oArea, vector v)
{
    float f = Uw_Bed(oArea, v.x, v.y) + UW_ROOM - (GetLocalFloat(oArea, "uw_surface") - UW_NECK);
    return f > 0.0 ? 0.0 : f;
}

/// o's depth at time t. A creature's: from where and how fast it was to where it is going, stopping there softly.
float Uw_Depth(object o, float t)
{
    if (GetLocalInt(o, "uw_in"))
        return Uw_F(o, "d");
    float a = Uw_F(o, "a"), b = Uw_F(o, "b"), n = Uw_F(o, "n"), k = n > 0.0 ? (t - Uw_F(o, "t")) / n : 1.0;
    if (k >= 1.0)
        return b;
    k = k < 0.0 ? 0.0 : k;
    float r = 1.0 - k;
    return b + (a - b) * r * r * (1.0 + 2.0 * k) + Uw_F(o, "u") * n * k * r * r;
}

/// Sends o to a depth over n seconds from t. A player gets there at a swimmer's speed, unless a key says otherwise.
void Uw_To(object o, float fDepth, float t, float n)
{
    if (GetLocalInt(o, "uw_in"))
    {
        Uw_S(o, "b", fDepth);
        SetLocalInt(o, "uw_go", TRUE);
        return;
    }
    if (Uw_F(o, "b") == fDepth)
        return;
    float a = Uw_Depth(o, t);
    Uw_S(o, "u", (Uw_Depth(o, t + 0.05) - a) / 0.05);
    Uw_S(o, "a", a);
    Uw_S(o, "b", fDepth);
    Uw_S(o, "t", t);
    Uw_S(o, "n", n);
}

/// A glide from a to b on one of o's axes: the engine starts one at the last one's end, so the start is set first.
void Uw_Lerp(object o, int nAxis, float a, float b, float n = UW_GLIDE)
{
    SetObjectVisualTransform(o, nAxis, a);
    if (a != b)
        SetObjectVisualTransform(o, nAxis, b, OBJECT_VISUAL_TRANSFORM_LERP_LINEAR, n);
}

/// How far from here p is drawn f seconds from now. Later than now: on along its way. Earlier: where it was, from the
/// last places (Uw_Think): a speed would jump whenever a swimmer starts or stops.
vector Uw_Lead(object p, float f, float t, vector vWay)
{
    if (f >= 0.0)
        return vWay * f;
    vector v = GetPosition(p), w = Vector(v.x, v.y, t), u;
    int i, n = GetLocalInt(p, "uw_past"), nMost = n < UW_PAST ? n : UW_PAST;
    f += t;
    for (i = 0; i < nMost; i++)
    {
        u = GetPositionFromLocation(GetLocalLocation(p, "uw_past" + IntToString((n - i) % UW_PAST)));
        if (u.z <= f)
        {
            f = w.z - u.z > 0.001 ? (f - u.z) / (w.z - u.z) : 0.0;
            w = u + (w - u) * f;
            return Vector(w.x - v.x, w.y - v.y);
        }
        w = u;
    }
    return Vector(w.x - v.x, w.y - v.y);
}

/// The floor at a place, or at the area's edge next to it: past the edge the engine answers with a height of its own.
float Uw_Ground(object oArea, vector v)
{
    return GetGroundHeight(Location(oArea, Vector(Uw_Mid(v.x, 0.0, GetAreaSize(AREA_WIDTH, oArea) * 10.0 - 0.01), Uw_Mid(v.y, 0.0, GetAreaSize(AREA_HEIGHT, oArea) * 10.0 - 0.01), v.z), 0.0));
}

/// What lifts o from the floor under it to a depth. vLead: the way it goes in the time meant.
float Uw_Lift(object o, float fDepth, vector vLead)
{
    vector v = GetPosition(o);
    if (vLead.x != 0.0 || vLead.y != 0.0)
    {
        float z = Uw_Ground(GetArea(o), v + vLead);
        v.z = fabs(z - v.z) < 2.0 ? z : v.z;
    }
    // At the surface a swimmer lies a little deeper, for the water to reach their neck (Uw_Think).
    return Uw_Z(o) - UW_NECK - v.z + fDepth - (fDepth > -0.7 ? Uw_F(o, "sink") * (1.0 + (fDepth < 0.0 ? fDepth : 0.0) / 0.7) : 0.0);
}

/// A sea creature's glide, ten times a second.
void Uw_Glide(object o, float t, float fLean = 0.0)
{
    float d = Uw_Depth(o, t), l = Uw_F(o, "l");
    vector v = GetPosition(o), vWay = Vector((v.x - Uw_F(o, "x")) / UW_TICK, (v.y - Uw_F(o, "y")) / UW_TICK);
    vWay = VectorMagnitude(vWay) > 14.0 ? Vector() : vWay;
    Uw_S(o, "x", v.x);
    Uw_S(o, "y", v.y);
    Uw_S(o, "d", d);
    // Setting one starts the other over, so both are set.
    if (fabs(fLean - l) > 0.3)
        Uw_Lerp(o, OBJECT_VISUAL_TRANSFORM_ROTATE_Y, -l, -l - (fLean - l) * 0.56);
    Uw_S(o, "l", l + (fLean - l) * 0.28);
    Uw_Lerp(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, Uw_Lift(o, d, Vector()), Uw_Lift(o, Uw_Depth(o, t + UW_GLIDE), vWay * UW_GLIDE));
}

/// Holds o for good. A client plays an ended glide again whenever the body moves, and only a new value without a glide
/// ends that: so a hair is added.
void Uw_Settle(object o, float fLift, float fLean, float fRoll)
{
    SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, fLift + 0.004);
    SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_ROTATE_Y, 0.01 - fLean);
    SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_ROTATE_Z, fRoll + 0.01);
    Uw_S(o, "za", fLift);
    Uw_S(o, "zb", fLift);
    Uw_S(o, "la", fLean);
    Uw_S(o, "lb", fLean);
    Uw_S(o, "ra", fRoll);
    Uw_S(o, "rb", fRoll);
    Uw_S(o, "gn", 0.0);
}

/// How far back from v the camera can go, at most fMost, before it is in rock, looking along fFace at height z. The server
/// isn't told which way it looks: with the keys it is behind the swimmer, and in a turn (nTurn: 1 left, -1 right) still
/// where it was behind them. The client's own check starts at the feet, under the drawn bed, and is off in the water.
float Uw_RoomAt(object oArea, vector v, float fFace, float z, int nTurn, float fMost)
{
    vector u, w;
    float r;
    int i, nFrom = nTurn > 0 ? -3 : -1, nTo = nTurn < 0 ? 3 : 1;
    for (i = nFrom; i <= nTo; i++)
    {
        u = AngleToVector(fFace + 180.0 + 20.0 * i);
        for (r = 1.0; r < fMost + 0.6; r += 0.7)
        {
            w = v + u * r;
            location l = Location(oArea, w, 0.0);
            if ((GetSurfaceMaterial(l) == UW_WATER ? Uw_Bed(oArea, w.x, w.y) : GetGroundHeight(l)) > z)
            {
                // The step, and as much again: a slope comes further out below, and the picture is wider than its middle.
                fMost = r > 1.8 ? r - 1.3 : 0.4;
                break;
            }
        }
    }
    return fMost;
}
float Uw_Room(object p, float fMost)
{
    return Uw_RoomAt(GetArea(p), GetPosition(p), GetFacing(p), Uw_Z(p) + Uw_F(p, "d") + 1.5, GetLocalInt(p, "uw_turn"), fMost);
}

/// The camera is fFar away and looks down at fPitch: what Uw_Pan starts from. The server can't ask the client.
void Uw_Seen(object p, float fFar, float fPitch)
{
    SetLocalInt(p, "uw_pan", GetLocalInt(p, "uw_pan") + 1); // ends the pan under way
    Uw_S(p, "camf", fFar);
    Uw_S(p, "camp", fPitch);
}

/// One step of a pan, u of the way. In steps, as the client's own transitions can't keep the direction: for -1.0 they take
/// the camera's degrees for radians, and turn it to anywhere.
void Uw_PanStep(object p, int nPan, float f, float fFar, float a, float fPitch, float u, float du)
{
    if (!GetIsObjectValid(p) || GetLocalInt(p, "uw_pan") != nPan)
        return;
    u = Uw_Mid(u + du, 0.0, 1.0);
    float e = u * u * (3.0 - 2.0 * u), f2 = f + (fFar - f) * e, a2 = a + (fPitch - a) * e;
    Uw_S(p, "camf", f2);
    Uw_S(p, "camp", a2);
    SetCameraFacing(-1.0, f2, a2);
    if (u < 1.0)
        DelayCommand(UW_FRAME, Uw_PanStep(p, nPan, f, fFar, a, fPitch, u, du));
}

/// Moves p's (OBJECT_SELF's) camera, and leaves the way it looks to them. nSpeed: degrees a second.
void Uw_Pan(object p, float fFar, float fPitch, int nSpeed)
{
    float f = Uw_F(p, "camf"), a = Uw_F(p, "camp");
    if (f == 0.0) // not known yet
    {
        f = fFar;
        a = fPitch;
    }
    float n = fabs(fPitch - a), m = fabs(fFar - f) * 10.0;
    n = Uw_Mid((n > m ? n : m) / nSpeed, UW_FRAME, 1.5);
    Uw_Seen(p, f, a);
    Uw_PanStep(p, GetLocalInt(p, "uw_pan"), f, fFar, a, fPitch, 0.0, UW_FRAME / n);
}

/// The camera where there is this much room: beside a rock it goes up and looks down, for closer in they would leave the
/// picture. Under the water it can't go far up.
void Uw_View(object p, float fRoom, int nSpeed)
{
    int bUnder = GetLocalInt(p, "uw_look");
    float fPitch = bUnder ? 82.0 : 68.0, fFar = Uw_Mid(fRoom / sin(fPitch), bUnder ? 3.5 : 6.0, bUnder ? 8.0 : 9.0);
    if (fRoom < fFar * sin(fPitch))
        fPitch = Uw_Mid(asin(Uw_Mid(fRoom / fFar, 0.0, 1.0)), 12.0, fPitch);
    Uw_S(p, "room", fRoom);
    Uw_Pan(p, fFar, fPitch, nSpeed);
}

void High_Off(object p);
void High_Unlay(object p);

/// bSoft: the camera and the lift are left to Uw_Ashore.
void Uw_Clear(object p, int bSoft = FALSE)
{
    // Looking down beside a rock is for the water.
    if (GetLocalInt(p, "uw_look") || (Uw_F(p, "room") > 0.0 && Uw_F(p, "room") < 9.0))
        Uw_Pan(p, 8.0, 62.0, CAMERA_TRANSITION_TYPE_MEDIUM);
    Uw_Settle(p, 0.0, 0.0, 0.0);
    SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_ANIMATION_SPEED, 1.0);
    SetCameraFlags(p);
    if (!bSoft)
    {
        SetCameraLimits(p); // resets the height a frame later
        SetCameraHeight(p, 0.0);
    }
    UwPose_Set(p, "none");
    Uw_Rate(p, 1.0);
    string s = "a,b,f,t,n,u,za,zb,la,lb,ra,rb,gt,gn,l,lt,r,rt,c,cz,cat,d,vz,vx,vy,x,y,h,m,top,low,want,at,face,poset,sidet,sink,tall,lag,hold,h0,room,roomt,turnt,";
    while (s != "")
    {
        int k = FindSubString(s, ",");
        DeleteLocalFloat(p, "uw_" + GetStringLeft(s, k));
        s = GetSubString(s, k + 1, 999);
    }
    DeleteLocalString(p, "uw_pose");
    DeleteLocalInt(p, "uw_in");
    DeleteLocalInt(p, "uw_go");
    DeleteLocalInt(p, "uw_ramp");
    DeleteLocalInt(p, "uw_late");
    DeleteLocalInt(p, "uw_past");
    DeleteLocalInt(p, "uw_look");
    DeleteLocalInt(p, "uw_new");
    DeleteLocalInt(p, "uw_turn");
    DeleteLocalInt(p, "uw_dead");
    DeleteLocalInt(p, "uw_strip");
    if (GetLocalInt(p, "uw_fly"))
        High_Off(p);
    else if (GetLocalInt(p, "uw_rails"))
        High_Unlay(p);
}

/// The swim body, or p's own: which one that was is kept on p, in case the server stops while they swim.
void Uw_Body(object p, int bSwim)
{
    int n = GetPhenoType(p), bOn = n == UW_BODY || n == UW_BODY_LARGE;
    if (bSwim && !bOn)
    {
        SetLocalInt(p, "uw_legs", n);
        SetPhenoType(n == PHENOTYPE_BIG ? UW_BODY_LARGE : UW_BODY, p);
    }
    else if (!bSwim && bOn)
        SetPhenoType(GetLocalInt(p, "uw_legs"), p);
}

/// Shows the cloak o again.
void Uw_CloakBack(object o)
{
    DeleteLocalInt(o, "uw_flip");
    if (!GetLocalInt(o, "uw_bare"))
        SetHiddenWhenEquipped(o, FALSE);
}

/// A client that changes the body at the same time misses the cloak's return: once more when that is over.
void Uw_CloakAgain(object p, object o)
{
    if (GetItemInSlot(INVENTORY_SLOT_CLOAK, p) != o || GetHiddenWhenEquipped(o) || GetLocalInt(p, "uw_fly"))
        return;
    SetLocalInt(o, "uw_flip", TRUE);
    SetHiddenWhenEquipped(o, TRUE);
    DelayCommand(0.5, Uw_CloakBack(o));
}

/// Takes p's cloak off their back for a leap (its own bones know none of these animations), or gives it back. Marked on
/// the cloak, which is saved with the character: after a crash it comes back at their next login.
void Uw_Cloak(object p, int bOff)
{
    object o = GetItemInSlot(INVENTORY_SLOT_CLOAK, p);
    if (bOff)
    {
        if (!GetIsObjectValid(o) || (GetHiddenWhenEquipped(o) && !GetLocalInt(o, "uw_flip")))
            return;
        SetHiddenWhenEquipped(o, TRUE);
        SetLocalInt(o, "uw_bare", TRUE);
        SetLocalObject(p, "uw_cloak", o);
        return;
    }
    object oOff = GetLocalObject(p, "uw_cloak");
    o = GetIsObjectValid(oOff) ? oOff : o;
    DeleteLocalObject(p, "uw_cloak");
    DeleteLocalInt(p, "uw_strip");
    if (!GetLocalInt(o, "uw_bare"))
        return;
    DeleteLocalInt(o, "uw_bare");
    Uw_CloakBack(o);
    DelayCommand(1.5, Uw_CloakAgain(p, o));
}

/// Gives the legs and the cloak back to anyone out of the water: also after a teleport or a crash.
void Uw_Legs(object p)
{
    if (!GetLocalInt(p, "uw_fly") && GetIsObjectValid(GetArea(p)) && !(Uw_IsArea(GetArea(p)) && Uw_OnWater(p)))
    {
        Uw_Body(p, FALSE);
        if (!GetLocalInt(p, "uw_strip")) // a runner's, just before the leap
            Uw_Cloak(p, FALSE);
    }
}

/// The up and down keys p holds, as drive flags. The client's own word if this NWNX gives it (uw_event), else read from
/// the way p moves: Q and E alone go sideways, with W they go ahead at 45 degrees to the facing.
int Uw_Keys(object p, float x, float y, float h, float t)
{
    if (GetLocalInt(p, "uw_sidet"))
    {
        DeleteLocalInt(p, "uw_sidet");
        Uw_S(p, "sidet", t + 0.4);
    }
    if (Uw_F(p, "sidet") > t)
        return GetLocalInt(p, "uw_side");
    if (GetLocalInt(GetModule(), "uw_drive"))
        return GetLocalInt(p, "uw_keys");
    int n;
    if (h > 0.5 && GetCurrentAction(p) == ACTION_INVALID)
    {
        if (!GetLocalInt(GetModule(), "uw_told"))
        {
            SetLocalInt(GetModule(), "uw_told", TRUE);
            Uw_Log("this NWNX has not got our patch (nwnx/): Q and E are guessed from the movement, and diving is rougher.");
        }
        float f = VectorToAngle(Vector(x, y)) - GetFacing(p);
        f = f > 180.0 ? f - 360.0 : f < -180.0 ? f + 360.0 : f;
        n = fabs(f) < 28.0 || fabs(f) > 152.0 ? 0 : f > 0.0 ? UW_KEY_DOWN : UW_KEY_UP;
    }
    // Seen twice running, so a turn isn't taken for a key.
    int nLast = GetLocalInt(p, "uw_guess"), nKeys = GetLocalInt(p, "uw_keys");
    SetLocalInt(p, "uw_guess", n);
    if (n != nLast || n == nKeys)
        return nKeys;
    SetLocalInt(p, "uw_keys", n);
    return n;
}

void High_Height(object p, float f);

/// The camera stands on the floor under the player, exactly as high as it is told: brought after the body softly. Any
/// new look of the body (armour, a phenotype) resets it, so it is told twice a second even when still.
void Uw_Camera(object p, float d, vector vLead, float dt, float t)
{
    float a = Uw_F(p, "cz"), b = Uw_F(p, "hold");
    if (b > t)
        return;
    if (b > 0.0) // from a walker's height: the depth that gives it here
    {
        Uw_S(p, "hold", 0.0);
        a = Uw_Mid((UW_WALKER - Uw_F(p, "h0") - Uw_Lift(p, 0.0, vLead)) / (1.0 + Uw_F(p, "h0") * 0.5), -1.0, 0.0);
    }
    a += (d - a) * dt / (UW_TRAIL + dt);
    Uw_S(p, "cz", a);
    b = Uw_F(p, "h0") * (1.0 - 0.5 * Uw_Mid(-a, 0.0, 1.0)) + Uw_Lift(p, a, vLead);
    if (fabs(b - Uw_F(p, "c")) > 0.004 || t > Uw_F(p, "cat"))
    {
        Uw_S(p, "c", b);
        Uw_S(p, "cat", t + 0.5);
        High_Height(p, b);
    }
}

/// Out of the water: what is left of the lift goes softly, the camera's and the body's.
void Uw_Ashore(object p, float fLift)
{
    if (!GetIsObjectValid(p) || GetLocalInt(p, "uw_in"))
        return;
    fLift *= 0.9;
    if (fLift < 0.01)
    {
        Uw_Settle(p, 0.0, 0.0, 0.0);
        SetCameraLimits(p);
        SetCameraHeight(p, 0.0);
        return;
    }
    SetCameraHeight(p, UW_WALKER + fLift);
    DelayCommand(UW_FRAME, Uw_Ashore(p, fLift));
}

/// The sinking is over: the body lies still.
void Uw_Rest(object p)
{
    if (GetLocalInt(p, "uw_dead"))
    {
        SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_ANIMATION_SPEED, 1.0);
        Uw_Settle(p, Uw_Lift(p, Uw_F(p, "d"), Vector()) - UW_LAID, Uw_F(p, "l"), Uw_F(p, "r"));
    }
}

/// How steeply the bed rises along a direction, in degrees.
float Uw_Slope(object p, float fWay)
{
    vector v = GetPosition(p), w = AngleToVector(fWay) * 0.6;
    float a = Uw_Bed(GetArea(p), v.x - w.x, v.y - w.y), b = Uw_Bed(GetArea(p), v.x + w.x, v.y + w.y);
    return a > Uw_Z(p) || b > Uw_Z(p) ? 0.0 : Uw_Mid(atan((b - a) / 1.2), -35.0, 35.0);
}

/// A dead diver sinks to the bed on one long glide, to lie along its slope; returns the time until the next look. The dead bodies settle on
/// their backs by themselves once the feet are down.
float Uw_Dead(object p, float dt, float t)
{
    vector v = GetPosition(p);
    float fBed = Uw_Bed(GetArea(p), v.x, v.y) - (Uw_Z(p) - UW_NECK), d = Uw_F(p, "d");
    fBed = fBed > 0.0 ? 0.0 : fBed;
    if (!GetLocalInt(p, "uw_dead"))
    {
        SetLocalInt(p, "uw_dead", TRUE);
        DeleteLocalInt(p, "uw_keys");
        Uw_S(p, "vz", 0.0);
        Uw_S(p, "want", 0.0);
        DeleteLocalString(p, "uw_pose");
        UwPose_Set(p, "none");
        Uw_Rate(p, 1.0);
        Uw_S(p, "m", 1.0);
        float n = (d - fBed) / UW_SINK, l = Uw_F(p, "l"), fLean = -Uw_Slope(p, GetFacing(p)), fRoll = Uw_Slope(p, GetFacing(p) + 90.0);
        n = n < 0.8 ? 0.8 : n;
        SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_ANIMATION_SPEED, 3.0); // the pose takes 12 s to settle
        Uw_Lerp(p, OBJECT_VISUAL_TRANSFORM_ROTATE_Y, -l, -fLean, n);
        Uw_Lerp(p, OBJECT_VISUAL_TRANSFORM_ROTATE_Z, Uw_F(p, "r"), fRoll, n);
        Uw_Lerp(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, Uw_Lift(p, d, Vector()) + UW_BELLY * (1.0 - cos(l)), Uw_Lift(p, fBed, Vector()) - UW_LAID, n);
        Uw_S(p, "l", fLean);
        Uw_S(p, "r", fRoll);
        if (d <= fBed)
            DelayCommand(4.0, Uw_Rest(p));
    }
    if (d > fBed && d - UW_SINK * dt <= fBed)
        DelayCommand(3.0, Uw_Rest(p)); // a slow client is still drawing the sinking
    d -= UW_SINK * dt;
    d = d < fBed ? fBed : d;
    Uw_S(p, "d", d);
    Uw_Camera(p, d, Vector(), dt, t);
    return d > fBed ? UW_FRAME * 2.0 : 0.5;
}

/// Moves p on by dt: its depth, its lean and its camera.
void Uw_Frame(object p, float dt, float t)
{
    // From the one lag to the other softly, and not for a key let go: on the ramp the step would be a jump.
    float fLag = Uw_F(p, "lag");
    fLag += ((GetLocalInt(p, "uw_keys") & 3 ? UW_LAG : GetCurrentAction(p) != ACTION_INVALID ? UW_LAG_CLICK : fLag) - fLag) * dt / (0.4 + dt);
    Uw_S(p, "lag", fLag);
    float d = Uw_F(p, "d"), vz = Uw_F(p, "vz"), fWant = Uw_F(p, "want"), fTop = Uw_F(p, "top"), fLow = Uw_F(p, "low");
    vz += (fWant - vz) * dt / (UW_WEIGHT + dt);
    float fUp = (fTop - d) / UW_BRAKE, fDown = (fLow - d) / UW_BRAKE;
    fUp = fWant > 0.0 && fTop == 0.0 && fUp < 0.3 ? 0.3 : fUp; // the last hand's breadth to the air isn't crept
    vz = vz > fUp && fUp >= 0.0 ? fUp : vz;
    vz = vz < fDown ? (fDown > 4.0 ? 4.0 : fDown) : vz;
    vz = fabs(vz) < 0.01 ? 0.0 : vz;
    d += vz * dt;
    if (d > -0.01 && fWant >= 0.0)
    {
        d = 0.0;
        vz = 0.0;
    }
    Uw_S(p, "d", d);
    Uw_S(p, "vz", vz);

    float l = Uw_F(p, "l"), r = Uw_F(p, "r"), lt = Uw_F(p, "lt"), rt = Uw_F(p, "rt");
    l += (lt - l) * dt / (UW_TURN + dt);
    r += (rt - r) * dt / (UW_TURN + dt);
    Uw_S(p, "l", l);
    Uw_S(p, "r", r);

    // The lines the client draws now. Setting one starts the others over, so all three are always set together, each
    // from where it is. The client hears of new ones some milliseconds early or late, a little jump each time: with our
    // NWNX, which sends a line's rest, they are kept while true, and at a steady speed they are long.
    vector vWay = Vector(Uw_F(p, "vx"), Uw_F(p, "vy"));
    vector vLead = Uw_Lead(p, fLag, t, vWay);
    int bLate = fabs(vLead.x) + fabs(vLead.y) > 0.02;
    SetLocalInt(p, "uw_late", bLate);
    // A lean turns the body about its feet: its middle is put back.
    float z = Uw_Lift(p, d, vLead) + UW_BELLY * (1.0 - cos(l)), n = Uw_F(p, "gn"), k = n > 0.0 ? Uw_Mid((t - Uw_F(p, "gt")) / n, 0.0, 1.0) : 1.0;
    float fz = Uw_F(p, "za") + (Uw_F(p, "zb") - Uw_F(p, "za")) * k, fl = Uw_F(p, "la") + (Uw_F(p, "lb") - Uw_F(p, "la")) * k;
    float fr = Uw_F(p, "ra") + (Uw_F(p, "rb") - Uw_F(p, "ra")) * k;
    int bMoves = bLate || vz != 0.0 || fabs(vWay.x) + fabs(vWay.y) > 0.1 || fabs(lt - l) + fabs(rt - r) > 1.0;
    if (GetLocalInt(p, "uw_new") || fabs(fz - z) > 0.025 || fabs(fl - l) > 1.5 || fabs(fr - r) > 1.5 || (bMoves && (k * n > n - UW_GLIDE * 0.9 || !GetLocalInt(GetModule(), "uw_drive"))))
    {
        DeleteLocalInt(p, "uw_new");
        fz = fabs(fz - z) < 1.5 ? fz : z; // from where it is drawn, never a jump, but when put elsewhere
        int bLong = fabs(vz - fWant) < 0.1 && fabs(lt - l) < 3.0 && fabs(fTop - d) > UW_FALL && fabs(fLow - d) > UW_FALL;
        n = bLong ? UW_GLIDE * 3.0 : UW_GLIDE;
        k = bLong ? 0.918 : 0.565; // 1 - e^(-n / UW_TURN)
        // Where it will be when the glide ends: the same weight, and the same brakes.
        float fEnd = d + vz * n;
        if (!bLong)
        {
            fEnd = d + fWant * n + (vz - fWant) * UW_WEIGHT * UW_EASE;
            float f = d + (fTop - d) * UW_EASE;
            fEnd = vz == 0.0 && fWant == 0.0 ? d : fEnd > f && fTop >= d ? f : fEnd;
            f = d + (fLow - d) * UW_EASE;
            fEnd = fEnd < f ? f : fEnd;
        }
        l += (lt - l) * k;
        z = Uw_Lift(p, fEnd, Uw_Lead(p, fLag + n, t, vWay)) + UW_BELLY * (1.0 - cos(l));
        r += (rt - r) * k;
        Uw_S(p, "za", fz);
        Uw_S(p, "zb", z);
        Uw_S(p, "la", fl);
        Uw_S(p, "lb", l);
        Uw_S(p, "ra", fr);
        Uw_S(p, "rb", r);
        Uw_S(p, "gt", t);
        Uw_S(p, "gn", n);
        // On a player's body Y pitches (plus is nose up), Z rolls and X turns, whichever way it faces.
        Uw_Lerp(p, OBJECT_VISUAL_TRANSFORM_ROTATE_Y, -fl, -l, n);
        Uw_Lerp(p, OBJECT_VISUAL_TRANSFORM_ROTATE_Z, fr, r, n);
        Uw_Lerp(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, fz, z, n);
    }

    else if (n > 0.0 && k >= 1.0 && !bMoves)
        Uw_Settle(p, fz, fl, fr);
    Uw_Camera(p, d, vLead, dt, t);
}

void Uw_Pose(object p, string s, float t)
{
    if (s == GetLocalString(p, "uw_pose") || t < Uw_F(p, "poset"))
        return;
    SetLocalString(p, "uw_pose", s);
    Uw_S(p, "poset", t + 0.4);
    UwPose_Set(p, s);
    // The engine ties the stroke to the ground covered: too quick for a swimmer. Blows keep their speed.
    float f = s == "swim" ? 0.6 : s == "dash" || s == "surface" ? 0.75 : s == "tread" ? 1.0 : 0.8;
    SetObjectVisualTransform(p, OBJECT_VISUAL_TRANSFORM_ANIMATION_SPEED, f);
    SetLocalInt(p, "uw_new", TRUE); // it starts the glides over
}

/// What a player in the water does next, dt seconds after the last time.
void Uw_Think(object p, float dt, float t)
{
    object oArea = GetArea(p);
    vector v = GetPosition(p);
    float x = (v.x - Uw_F(p, "x")) / dt, y = (v.y - Uw_F(p, "y")) / dt, h = sqrt(x * x + y * y);
    Uw_S(p, "x", v.x);
    Uw_S(p, "y", v.y);
    if (h > 14.0) // put somewhere else
    {
        x = 0.0;
        y = 0.0;
        h = 0.0;
        DeleteLocalInt(p, "uw_past");
    }
    int nPast = GetLocalInt(p, "uw_past") + 1; // counts on: Uw_Lead looks at the last few
    SetLocalInt(p, "uw_past", nPast);
    SetLocalLocation(p, "uw_past" + IntToString(nPast % UW_PAST), Location(oArea, Vector(v.x, v.y, t), 0.0));
    Uw_S(p, "vx", x);
    Uw_S(p, "vy", y);
    int nKeys = Uw_Keys(p, x, y, h, t);
    SetLocalInt(p, "uw_ramp", h > 0.5 && fabs(Uw_Ground(oArea, v + Vector(x, y) * 0.2) - v.z) > 0.08);
    // How much deeper than a small one they lie at the surface: as far as the bed has room, and not all at once.
    float fSink = Uw_F(p, "sink");
    fSink += Uw_Mid(Uw_Mid(Uw_Z(p) - UW_NECK + 0.15 - Uw_Bed(oArea, v.x, v.y), 0.0, Uw_F(p, "tall")) - fSink, -0.05, 0.05);
    Uw_S(p, "sink", fSink);
    h = (h + Uw_F(p, "h")) / 2.0;
    Uw_S(p, "h", h);
    Uw_S(p, "f", Uw_Lift(p, Uw_F(p, "d"), Vector())); // for uw_i_sea

    float d = Uw_F(p, "d"), vz = Uw_F(p, "vz"), fWant, fLevel = 1.0, fTo = 1.0;
    // uw_goal: the click's target (uw_event); the engine names none until the attacker is in reach.
    object o = GetCurrentAction(p) == ACTION_ATTACKOBJECT ? GetAttackTarget(p) : OBJECT_INVALID;
    if (!GetIsObjectValid(o) && GetCurrentAction(p) == ACTION_ATTACKOBJECT)
        o = GetLocalObject(p, "uw_goal");
    int bFight = GetIsObjectValid(o) && (GetLocalInt(o, "uw_sea") || GetLocalInt(o, "uw_in")) && !GetIsDead(o), bDown = nKeys & UW_KEY_DOWN, bUp = nKeys & UW_KEY_UP;
    // A round begun out of reach in depth was refused (uw_event), and the engine won't ask again: told afresh.
    object oWait = GetLocalObject(p, "uw_wait");
    if (GetIsObjectValid(oWait) && (GetIsDead(oWait) || GetCurrentAction(p) != ACTION_ATTACKOBJECT))
        DeleteLocalObject(p, "uw_wait");
    else if (GetIsObjectValid(oWait) && fabs(Uw_F(oWait, "d") - Uw_F(p, "d")) < 1.3)
    {
        DeleteLocalObject(p, "uw_wait");
        ClearAllActions(TRUE);
        ActionAttack(oWait);
    }
    if (bDown || bUp)
    {
        // Level and vertical speed share one limit: at a slope the engine is told to swim slower.
        DeleteLocalInt(p, "uw_go");
        if (h > 0.4 && (nKeys & 3 || !GetLocalInt(GetModule(), "uw_drive")))
        {
            fLevel = cos(UW_SLOPE);
            fWant = Uw_Mid(h * tan(UW_SLOPE), 0.8, UW_FALL);
        }
        else
            fWant = UW_FALL;
        fWant = bDown ? -fWant : fWant;
        // At the surface or the bed there is no slope left to share.
        if (bUp && d > -0.3)
            fLevel = 1.0;
    }
    else if (bFight || GetLocalInt(p, "uw_go"))
    {
        float r = bFight ? GetDistanceBetween(p, o) : 0.0;
        fTo = bFight ? Uw_F(o, "d") : Uw_F(p, "b");
        fTo = Uw_Mid(fTo, Uw_Deepest(oArea, v), 0.0);
        if (bFight && fabs(fTo - d) > 0.3)
            fLevel = Uw_Mid(r / sqrt(r * r + (fTo - d) * (fTo - d)), 0.55, 1.0);
        float n = h > 0.5 ? (r - 2.0) / h : 0.0; // straight at it, there as it comes into reach
        fWant = Uw_Mid((fTo - d) / (n < 0.6 ? 0.6 : n), -UW_FALL, UW_FALL);
        if (!bFight && fabs(fTo - d) < 0.02)
            DeleteLocalInt(p, "uw_go");
    }

    // The deepest place here and just ahead. What rises further on (the wreck's side) is climbed in time: as steep as
    // needed, and where that is faster than a body goes up, the way ahead is swum slower.
    float fLow = Uw_Deepest(oArea, v), f = Uw_Deepest(oArea, Vector(v.x + x * 0.3, v.y + y * 0.3)), fClimb;
    fLow = f > fLow ? f : fLow;
    if (h > 0.5)
    {
        fClimb = (Uw_Deepest(oArea, Vector(v.x + x * 0.7, v.y + y * 0.7)) - d) / 0.6;
        f = (Uw_Deepest(oArea, Vector(v.x + x * 1.2, v.y + y * 1.2)) - d) / 1.1;
        fClimb = f > fClimb ? f : fClimb;
        if (fClimb > fWant && fClimb > 0.0)
        {
            fWant = fClimb > UW_FALL ? UW_FALL : fClimb;
            fLevel = fClimb > UW_FALL ? Uw_Mid(UW_FALL / fClimb, 0.35, fLevel) : fLevel;
        }
    }
    float fTop = fTo <= 0.0 && fTo > d ? fTo : 0.0, fBottom = fTo <= 0.0 && fTo < d && fTo > fLow ? fTo : fLow;
    if (fWant == 0.0 && d < fLow)
        fWant = (fLow - d) / UW_BRAKE;
    Uw_S(p, "want", fWant);
    Uw_S(p, "top", fTop);
    Uw_S(p, "low", fBottom);
    if (!GetLocalInt(p, "uw_go") && !bFight)
        Uw_S(p, "b", d);

    // The level speed gathers from a third, and shares the limit.
    float m = Uw_F(p, "m"), fMod = h < 0.3 ? 0.4 : m + Uw_Mid(fLevel - m, -0.12, 0.12);
    if (fabs(fMod - m) > 0.02)
    {
        Uw_S(p, "m", fMod);
        Uw_Rate(p, fMod);
    }

    // The body lies along its path; nose down is plus. A little roll into a turn.
    float fSlope = fabs(vz) < 0.15 ? 0.0 : atan(vz / (h < 0.3 ? 0.3 : h)), fFace = GetFacing(p), fRoll = fFace - Uw_F(p, "face");
    Uw_S(p, "face", fFace);
    fRoll = fRoll > 180.0 ? fRoll - 360.0 : fRoll < -180.0 ? fRoll + 360.0 : fRoll;
    // Which way they turn, kept until the camera has caught up.
    if (fabs(fRoll) > 2.0)
    {
        SetLocalInt(p, "uw_turn", fRoll > 0.0 ? 1 : -1);
        Uw_S(p, "turnt", t + 0.8);
    }
    else if (t > Uw_F(p, "turnt"))
        DeleteLocalInt(p, "uw_turn");
    fRoll = h > 0.5 ? Uw_Mid(fRoll / dt * -0.15, -18.0, 18.0) : 0.0;
    string s = d > -0.35 && fabs(vz) < 0.4 ? "surface" : fabs(fSlope) > 60.0 ? (vz < 0.0 ? "down" : "up") : h > 0.3 ? "swim" : "tread";
    if (s == "swim" && NWNX_Creature_GetMovementType(p) == NWNX_CREATURE_MOVEMENT_TYPE_RUN)
        s = "dash";
    // Blows, spells and a stroke backwards are upright.
    if ((bFight && GetDistanceBetween(p, o) < 3.5) || GetCurrentAction(p) == ACTION_CASTSPELL || nKeys == 2)
        s = "tread";
    Uw_Pose(p, s, t);
    s = GetLocalString(p, "uw_pose");
    f = s == "swim" || s == "dash" ? Uw_Mid(-fSlope, -60.0, 60.0) : s == "down" ? UwPose_Lean(p, "down") : s == "up" ? UwPose_Lean(p, "up") : 0.0;
    Uw_S(p, "lt", f);
    Uw_S(p, "rt", fRoll);
    // From above the water hides who is under it: one turn down to beside the diver, and one back up.
    if (d < -0.1 && fWant < 0.0 && !GetLocalInt(p, "uw_look"))
    {
        SetLocalInt(p, "uw_look", TRUE);
        Uw_View(p, Uw_Room(p, 9.0), CAMERA_TRANSITION_TYPE_MEDIUM);
    }
    else if (((d > -0.8 && vz > 0.2) || (d > -0.05 && fWant >= 0.0)) && GetLocalInt(p, "uw_look"))
    {
        DeleteLocalInt(p, "uw_look");
        Uw_View(p, Uw_Room(p, 9.0), CAMERA_TRANSITION_TYPE_SLOW);
    }
    // Between cliffs, four times a second. In open water it is theirs.
    else if (t > Uw_F(p, "roomt") && !GetLocalInt(p, "uw_fly"))
    {
        Uw_S(p, "roomt", t + 0.25);
        float fWas = Uw_F(p, "room"), fNow = Uw_Room(p, 9.0);
        if (fNow < fWas - 0.3 || (fWas < 9.0 && fNow > fWas + 0.6) || (fWas == 0.0 && fNow < 9.0))
            Uw_View(p, fNow, fNow < fWas ? CAMERA_TRANSITION_TYPE_FAST : CAMERA_TRANSITION_TYPE_MEDIUM);
        else if (fWas == 0.0)
            Uw_S(p, "room", fNow);
    }
}

#include "uw_i_high"

/// One player, every UW_FRAME (OBJECT_SELF is the player). t is in real seconds: a busy server's ticks come late.
void Uw_Tick(int i, float t, int nClock)
{
    object p = OBJECT_SELF, oArea = GetArea(p);
    if (GetLocalInt(p, "uw_run") != GetLocalInt(GetModule(), "uw_boot"))
        return; // newer scripts were loaded, and have their own
    int nFly = GetLocalInt(p, "uw_fly");
    // A leap ends on the scripts it began with.
    if ((nFly < 1 || nFly > 4) && Uw_Newer("diver", p, nClock, i, t))
        return;
    int nNow = GetMicrosecondCounter();
    float dt = Uw_Mid((nNow - nClock) / 1000000.0, 0.005, 0.4);
    t += dt;
    if (!GetIsObjectValid(oArea) || !Uw_IsArea(oArea))
    {
        if (GetIsObjectValid(oArea))
        {
            Uw_Clear(p);
            UwFx_Clear(p);
            Mark_Clear(p);
            High_Unlay(p);
            if (!Uw_IsArea(oArea))
            {
                DelayCommand(1.0, Uw_Legs(p));
                SetShaderUniformVec(p, Uw_Slot(), 0.0, 0.0, 0.0, 0.0);
                DeleteLocalInt(p, "uw_run");
                return;
            }
        }
        DelayCommand(0.5, Uw_Tick(0, t, nNow));
        return;
    }
    if (nFly && (nFly < 4 || !Uw_OnWater(p)))
    {
        if (nFly < 4)
            High_Frame(p, dt, t);
        else
            High_Wait(p, dt);
        // The camera's height goes in steps: too few to a drawn frame, and the way down jitters.
        DelayCommand(UW_FRAME / 4.0, Uw_Tick(i, t, nNow));
        return;
    }
    if (!Uw_OnWater(p))
    {
        if (GetLocalInt(p, "uw_in"))
        {
            float c = Uw_F(p, "c") - UW_WALKER, z = Uw_Lift(p, Uw_F(p, "d"), Vector());
            int bSoft = c > 0.0 && c < 3.0 && z < 3.0; // or put ashore by a script
            Uw_Clear(p, bSoft);
            UwFx_Clear(p);
            if (bSoft)
            {
                Uw_Lerp(p, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, z, 0.0, 0.3);
                Uw_Ashore(p, c);
            }
            // The legs at once: a swimmer lying over dry sand is in the air.
            DelayCommand(0.1, Uw_Legs(p));
        }
        High_Watch(p, dt);
        DelayCommand(UW_TICK, Uw_Tick(i, t, nNow));
        return;
    }
    if (nFly == 4 && !High_Under(p, dt))
    {
        // Quicker than any frame: the client's own camera height must not be seen.
        DelayCommand(UW_FRAME / 6.0, Uw_Tick(i, t, nNow));
        return;
    }
    if (!GetLocalInt(p, "uw_in"))
    {
        SetLocalInt(p, "uw_in", TRUE);
        Mark_Clear(p);
        if (!nFly)
        {
            High_Unlay(p);
            Uw_Seen(p, 0.0, 0.0); // they may have moved it since
        }
        vector v = GetPosition(p);
        Uw_S(p, "x", v.x);
        Uw_S(p, "y", v.y);
        Uw_S(p, "m", 1.0);
        Uw_S(p, "face", GetFacing(p));
        Uw_S(p, "h0", StringToFloat(Get2DAString("appearance", "HEIGHT", GetAppearanceType(p))));
        Uw_S(p, "at", t - UW_TICK);
        // The swim animations hold every race's neck about this far over UW_NECK, but not the dwarves'.
        Uw_S(p, "tall", Get2DAString("appearance", "RACE", GetAppearanceType(p)) == "D" ? 0.0 : 0.12);
        Uw_Cloak(p, TRUE); // it knows nothing of swimming, and a client that changes the body under it loses it
        Uw_Body(p, TRUE);
        // The new body puts the client's camera back to a walker's height: left there until that is over.
        Uw_S(p, "hold", t + 0.2);
        // Free to look up from below and down from above. New limits reset the client's height a frame later: only here.
        SetCameraLimits(p, 1.0, 89.0);
        // The client looks for walls from the feet, which are under the drawn bed: it would pull the camera in and let it go.
        SetCameraFlags(p, CAMERA_FLAG_DISABLE_COLLISION);
        // Down already (logged in so): on the bed at once.
        if (GetIsDead(p))
        {
            float fBed = Uw_Bed(oArea, v.x, v.y) - (Uw_Z(p) - UW_NECK);
            Uw_S(p, "d", fBed > 0.0 ? 0.0 : fBed);
        }
    }
    if (GetIsDead(p))
    {
        if (!GetLocalInt(p, "uw_dead"))
            UwFx_Clear(p);
        float n = Uw_Dead(p, dt, t); // not inside the call: its own DelayCommand would replace this one
        DelayCommand(n, Uw_Tick(i, t, nNow));
        return;
    }
    if (GetLocalInt(p, "uw_dead")) // raised, perhaps on the way down
    {
        DeleteLocalInt(p, "uw_dead");
        Uw_Settle(p, Uw_Lift(p, Uw_F(p, "d"), Vector()), Uw_F(p, "l"), Uw_F(p, "r"));
    }
    if (nFly == 4)
        High_In(p, t);
    float f = t - Uw_F(p, "at");
    if (f >= UW_TICK)
    {
        Uw_S(p, "at", t);
        Uw_Think(p, f, t);
        UwFx_Tick(p, Uw_F(p, "d"), Uw_F(p, "vz"), i++);
    }
    Uw_Frame(p, dt, t);
    // Still, there is nothing to draw between two thoughts.
    int bStill = !GetLocalInt(p, "uw_late") && Uw_F(p, "vz") == 0.0 && Uw_F(p, "want") == 0.0 && Uw_F(p, "h") < 0.1 && fabs(Uw_F(p, "d") - Uw_F(p, "cz")) < 0.005;
    // Over the ramp the floor sinks under a swimmer, and in a dive the body does: a camera told its height too seldom
    // for the client's frames goes in steps, so it is told twice as often then.
    int bFast = GetLocalInt(p, "uw_ramp") || fabs(Uw_F(p, "vz")) > 0.3;
    DelayCommand(bStill ? UW_TICK : bFast ? UW_FRAME / 2.0 : UW_FRAME, Uw_Tick(i, t, nNow));
}

/// This server run's number: a character's locals are saved with it, so a plain TRUE would outlive the run.
int Uw_Run()
{
    object m = GetModule();
    if (!GetLocalInt(m, "uw_boot"))
        SetLocalInt(m, "uw_boot", 2 + Random(30000) * 30000 + Random(30000));
    return GetLocalInt(m, "uw_boot");
}

void Uw_Start(object p)
{
    if (GetLocalInt(p, "uw_run") == Uw_Run())
        return;
    SetLocalInt(p, "uw_run", Uw_Run());
    DeleteLocalInt(p, "uw_code"); // saved with the character too
    DeleteLocalInt(p, "uw_keys");
    DeleteLocalInt(p, "uw_in"); // newer scripts loaded under a swimmer: in afresh, as their clock starts over
    SetShaderUniformVec(p, Uw_Slot(), Uw_Z(p), 1.0, 0.0, 0.0);
    AssignCommand(p, DelayCommand(0.5, Uw_Tick(0, 1.0, GetMicrosecondCounter())));
}
