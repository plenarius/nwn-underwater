/// @file   uw_i_sea.nss
/// @brief  Diving: sharks, shoals and weed.
///
/// A shark never walks. Four times a second its place, heading, pitch, roll and speed are worked out here (UwSea_Step),
/// it is put there on the floor (JumpToLocation) and its height and turns are sent as visual glides (UwSea_Draw). The
/// client draws a standing creature's new place as a straight glide of 0.512 s, so every other glide has that length
/// too and all of them add up to one smooth curve. Its real facing never changes (that would snap).
///
/// What an area has comes from waypoints: tag uw_shark (local string uw_resref: the creature's blueprint; its height does
/// not matter, local float uw_depth does), tags uw_fish1, uw_fish2, uw_fish3 (a shoal; uw_depth). Placeables tagged
/// uw_weed with a local float uw_tall (their height) bend aside for swimmers. A local float uw_scale resizes any placeable, and a shark by its blueprint.
#include "uw_i_main"

const float UW_SEA_BEAT = 0.25;   // seconds between two steps
const float UW_SEA_GLIDE = 0.512; // the client's own glide for a standing creature's new place
const float UW_SEA_NEAR = 45.0;   // a creature with no player this near does nothing
const float UW_SEA_REACH = 1.5;   // the most depth between two that can still touch
const float UW_SEA_TOP = -0.9;    // the highest a shark goes: its back fin cuts the surface
const int UW_SEA_ROAM = 0;
const int UW_SEA_CIRCLE = 1;
const int UW_SEA_CHARGE = 2;
const int UW_SEA_HOLD = 3; // teeth in, shaking
const int UW_SEA_BREAK = 4;
const int UW_SEA_FLEE = 5;
const int UW_SEA_BREATHE = 6;
const int UW_SEA_FIGHT = 7;      // face to face with someone who fights it, in reach of their arm
const int UW_SEA_ARC = 8;        // round them to another side, still in reach
const float UW_SEA_BOUT = 13.0;  // seconds face to face: two combat rounds
const float UW_SEA_SHOWN = 1.5;  // a number shows this far above the thing that was hit
const float UW_SEA_MIDDLE = 0.6; // a shark's feet are this much under the diver's it faces

float UwSea_F(object o, string s)
{
    return GetLocalFloat(o, "uws_" + s);
}
void UwSea_S(object o, string s, float f)
{
    SetLocalFloat(o, "uws_" + s, f);
}
float UwSea_Mid(float f, float a, float b)
{
    return f < a ? a : f > b ? b : f;
}
/// An angle brought to -180..180.
float UwSea_Wrap(float f)
{
    while (f > 180.0)
        f -= 360.0;
    while (f < -180.0)
        f += 360.0;
    return f;
}

/// The depth of someone whose feet are drawn at the height z, and back.
float UwSea_World(object oArea, float d) { return GetLocalFloat(oArea, "uw_surface") - UW_NECK + d; }

/// The depth at which the drawn bed lies at a place; the land and the area's edge are far above the water.
float UwSea_Floor(object oArea, float x, float y)
{
    float w = GetAreaSize(AREA_WIDTH, oArea) * 10.0, h = GetAreaSize(AREA_HEIGHT, oArea) * 10.0;
    return x < 3.0 || y < 3.0 || x > w - 3.0 || y > h - 3.0 ? 99.0 : Uw_Bed(oArea, x, y) - UwSea_World(oArea, 0.0);
}

/// How deep a diver is drawn.
float UwSea_DiverDepth(object p)
{
    return Uw_F(p, "f") - (Uw_Z(p) - UW_NECK - GetPosition(p).z);
}

int UwSea_IsHidden(object p)
{
    effect e = GetFirstEffect(p);
    while (GetIsEffectValid(e))
    {
        int n = GetEffectType(e);
        if (n == EFFECT_TYPE_SANCTUARY || n == EFFECT_TYPE_ETHEREAL)
            return TRUE;
        e = GetNextEffect(p);
    }
    return FALSE;
}

/// Whether a creature here may see or bite p at all.
int UwSea_IsPrey(object p, object oArea)
{
    return GetIsObjectValid(p) && GetArea(p) == oArea && GetLocalInt(p, "uw_in") && !GetIsDead(p) && !GetIsDM(p) &&
           !GetPlotFlag(p) && !UwSea_IsHidden(p);
}

/// Level distance and depth between o and p as one distance.
float UwSea_Distance(object o, object p)
{
    vector v = GetPosition(p);
    float x = v.x - UwSea_F(o, "x"), y = v.y - UwSea_F(o, "y"), z = UwSea_DiverDepth(p) - UwSea_F(o, "d");
    return sqrt(x * x + y * y + z * z);
}

/// The rule for every blow in the water, a creature's or a player's: fists and teeth don't reach far up or down.
int Uw_CanTouch(object a, object b)
{
    float x = GetLocalInt(a, "uw_sea") ? Uw_F(a, "d") : UwSea_DiverDepth(a),
          y = GetLocalInt(b, "uw_sea") ? Uw_F(b, "d") : UwSea_DiverDepth(b);
    return fabs(x - y) <= UW_SEA_REACH;
}

/// A place near its home with sea from depth fDepth to the bed with room to spare, out of the players' sight if there is
/// one.
location UwSea_Place(object oHome, float fDepth)
{
    object oArea = GetArea(oHome);
    vector v = GetPosition(oHome);
    location l, lAny = GetLocation(oHome);
    int n;
    for (n = 0; n < 40; n++)
    {
        float r = 2.0 + Random(200) / 10.0, a = IntToFloat(Random(360)), x = v.x + r * cos(a), y = v.y + r * sin(a);
        if (UwSea_Floor(oArea, x, y) > fDepth - 0.8)
            continue;
        l = Location(oArea, Vector(x, y, UwSea_World(oArea, -8.0)), 90.0);
        object p = GetNearestCreatureToLocation(CREATURE_TYPE_PLAYER_CHAR, PLAYER_CHAR_IS_PC, l);
        if (!GetIsObjectValid(p) || GetDistanceBetweenLocations(l, GetLocation(p)) > 18.0)
            return l;
        lAny = l;
    }
    return lAny;
}

/// Each kind's manner. v: cruising speed, m: top speed, w: turning, degrees a second, c: how fast it gathers speed,
/// p: steepest pitch, r: how wide it circles, h: its middle over its feet (what it turns about), g: room over the bed,
/// n: how far its nose is from there.
void UwSea_Manner(object o, int nApp)
{
    string s = GetLocalString(o, "uw_manner"); // its own, if its blueprint has one: nine numbers as here
    if (s == "")
        s = nApp == 448   ? "1.9 5.0 48 1.8 25 6.5 1.0 0.1 0.8 "  // hammerhead: sweeping
            : nApp == 447 ? "2.7 7.5 62 3.6 28 8.5 1.0 0.1 1.1 "  // mako: fast
                          : "1.5 4.6 30 1.3 24 7.5 1.0 0.1 1.1 "; // goblin and any other: slow and heavy
    string sKeys = "vmwcprhgn";
    int i;
    for (i = 0; i < 9; i++)
    {
        int k = FindSubString(s, " ");
        UwSea_S(o, "k" + GetSubString(sKeys, i, 1), StringToFloat(GetStringLeft(s, k)));
        s = GetSubString(s, k + 1, 99);
    }
}

void UwSea_Turn(object o, int nAxis, string s, float f, float fLeast, float fSeconds)
{
    if (fabs(f - UwSea_F(o, s)) < fLeast)
        return;
    UwSea_S(o, s, f);
    SetObjectVisualTransform(o, nAxis, f, OBJECT_VISUAL_TRANSFORM_LERP_LINEAR, fSeconds);
}

/// Sends the client the place, heading, pitch and roll o is to be drawn at when the glide ends. The names mislead: for
/// the client X is the heading (its real facing is north here), then Y the pitch, then Z the roll along the body. It turns
/// about the feet, so the middle is put back.
void UwSea_Draw(object o, vector v, float fZ, float fHead, float fPitch, float fRoll, float fSeconds = UW_SEA_GLIDE,
              float fTurn = UW_SEA_GLIDE)
{
    float a = fHead - 90.0, sr = sin(fRoll), sp = sin(fPitch) * cos(fRoll), h = UwSea_F(o, "kh"), cLast = UwSea_F(o, "rx");
    float xz = cos(a) * sr + sin(a) * sp, yz = sin(a) * sr - cos(a) * sp, zz = cos(fPitch) * cos(fRoll);
    UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_ROTATE_X, "rx", cLast + UwSea_Wrap(a - cLast), 0.4, fTurn);
    UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_ROTATE_Y, "ry", fPitch, 0.4, fTurn);
    UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_ROTATE_Z, "rz", fRoll, 0.4, fTurn);
    vector w = GetPosition(o);
    int bThere = GetIsDead(o);
    float x = bThere ? v.x - w.x : 0.0, y = bThere ? v.y - w.y : 0.0,
          z = bThere ? w.z : GetGroundHeight(Location(GetArea(o), Vector(v.x, v.y, w.z), 0.0));
    UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_X, "tx", x - h * xz, 0.01, fSeconds);
    UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Y, "ty", y - h * yz, 0.01, fSeconds);
    UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, "tz", fZ - z + h * (1.0 - zz), 0.01, fSeconds);
}

void UwSea_Mode(object o, int n, float fSeconds)
{
    SetLocalInt(o, "uws_mode", n);
    UwSea_S(o, "until", UwSea_F(o, "t") + fSeconds);
}

/// On the shark, so the log names it.
void UwSea_Wound(object p, int n)
{
    ApplyEffectToObject(DURATION_TYPE_INSTANT, EffectDamage(n, DAMAGE_TYPE_PIERCING), p);
}
void UwSea_Bite(object o, object p)
{
    if (GetIsDead(o) || !UwSea_IsPrey(p, GetArea(o)) || !Uw_CanTouch(o, p) || UwSea_Distance(o, p) > UwSea_F(o, "kn") + 2.0)
        return;
    int nLevel = GetHitDice(p), nRoll = d20(), nHit = nRoll + UW_BITE_HIT + nLevel,
        nDamage = d8() + UW_BITE_DAMAGE + nLevel / 2;
    int bHit = nRoll == 20 || (nRoll > 1 && nHit >= GetAC(p));
    SendMessageToPC(p, GetName(o) + " bites: " + (bHit ? "hit" : "miss") + " (" + IntToString(nRoll) + " + " +
                           IntToString(UW_BITE_HIT + nLevel) + " = " + IntToString(nHit) + ")");
    if (!bHit)
        return;
    AssignCommand(o, UwSea_Wound(p, nRoll == 20 ? 2 * nDamage : nDamage));
    ApplyEffectToObject(DURATION_TYPE_INSTANT, EffectVisualEffect(VFX_COM_BLOOD_LRG_RED), p);
}

/// The client shows a creature's damage numbers at its real place, on the floor far below. This shows n as p's blow at the
/// drawn body: a nameless thing there takes it. The blow itself must then be kept quiet (NWNX damage event).
void UwSea_Number(object o, object p, int n)
{
    float a = UwSea_F(o, "head"), v = UwSea_F(o, "v") * 0.3;
    object m = CreateObject(OBJECT_TYPE_PLACEABLE, "plc_invisobj",
                            Location(GetArea(o),
                                     Vector(UwSea_F(o, "x") + v * cos(a), UwSea_F(o, "y") + v * sin(a),
                                            UwSea_World(GetArea(o), UwSea_F(o, "d1") - UW_SEA_SHOWN)),
                                     0.0));
    SetName(m, GetName(o));
    SetUseableFlag(m, FALSE);
    SetPlotFlag(m, FALSE);
    SetHardness(0, m);
    ApplyEffectToObject(DURATION_TYPE_PERMANENT, EffectTemporaryHitpoints(2000), m);
    AssignCommand(
        p, DelayCommand(0.15, ApplyEffectToObject(DURATION_TYPE_INSTANT, EffectDamage(n, DAMAGE_TYPE_SLASHING), m)));
    DestroyObject(m, 3.0);
}

/// On a player: remembers whom they are attacking (the engine names the target only once it is in reach).
void UwSea_Note()
{
    object o;
    if (GetCurrentAction() == ACTION_ATTACKOBJECT)
    {
        o = GetAttackTarget();
        o = GetIsObjectValid(o) ? o : GetAttemptedAttackTarget();
        o = GetIsObjectValid(o) ? o : GetLocalObject(OBJECT_SELF, "uw_goal");
        // Still at it, out of reach for a moment.
        o = GetIsObjectValid(o) ? o : GetLocalObject(OBJECT_SELF, "uws_foe");
    }
    SetLocalObject(OBJECT_SELF, "uws_foe", o);
}

/// The player who has an attack order on o.
object UwSea_Foe(object o, object oArea)
{
    object pFoe;
    int i = 1;
    object p = GetNearestCreature(CREATURE_TYPE_PLAYER_CHAR, PLAYER_CHAR_IS_PC, o, i);
    while (GetIsObjectValid(p) && i < 5 && GetDistanceBetween(o, p) < 30.0)
    {
        if (!GetIsObjectValid(pFoe) && GetLocalObject(p, "uws_foe") == o && UwSea_IsPrey(p, oArea))
            pFoe = p;
        AssignCommand(p, UwSea_Note());
        p = GetNearestCreature(CREATURE_TYPE_PLAYER_CHAR, PLAYER_CHAR_IS_PC, o, ++i);
    }
    return pFoe;
}

/// Face to face with p, at the depth p has now: both would sink if each went to the other's.
void UwSea_Meet(object o, object p, float fSeconds)
{
    if (UwSea_F(o, "bout") < UwSea_F(o, "t"))
        UwSea_S(o, "fd", UwSea_DiverDepth(p) - UW_SEA_MIDDLE);
    UwSea_S(o, "bout", UwSea_F(o, "t") + 30.0);
    UwSea_Mode(o, UW_SEA_FIGHT, fSeconds);
}

int UwSea_Hunters(object p)
{
    int i, n;
    object o = GetObjectByTag("uw_sea");
    while (GetIsObjectValid(o))
    {
        n += GetLocalObject(o, "uws_prey") == p && !GetIsDead(o);
        o = GetObjectByTag("uw_sea", ++i);
    }
    return n;
}

/// Bends the weed next to a body out of its way; it swings back by itself. The client does both.
void UwSea_Straighten(object w, int n)
{
    if (GetLocalInt(w, "uws_bent") != n)
        return;
    SetObjectVisualTransform(w, OBJECT_VISUAL_TRANSFORM_ROTATE_Y, 0.0, OBJECT_VISUAL_TRANSFORM_LERP_SMOOTHERSTEP, 2.2);
    SetObjectVisualTransform(w, OBJECT_VISUAL_TRANSFORM_ROTATE_Z, 0.0, OBJECT_VISUAL_TRANSFORM_LERP_SMOOTHERSTEP, 2.2);
}
void UwSea_Bend(object w, float x, float y, float f)
{
    int n = GetLocalInt(w, "uws_bent") + 1;
    SetLocalInt(w, "uws_bent", n);
    float a = VectorToAngle(Vector(x, y)) - GetFacing(w); // Y lifts its front, Z leans it to its right
    SetObjectVisualTransform(w, OBJECT_VISUAL_TRANSFORM_ROTATE_Y, -cos(a) * f, OBJECT_VISUAL_TRANSFORM_LERP_EASE_OUT,
                             0.55);
    SetObjectVisualTransform(w, OBJECT_VISUAL_TRANSFORM_ROTATE_Z, -sin(a) * f, OBJECT_VISUAL_TRANSFORM_LERP_EASE_OUT,
                             0.55);
    DelayCommand(0.9, UwSea_Straighten(w, n));
}
void UwSea_Wake(object o, float z, float fDelay)
{
    int i = 1;
    object w = GetNearestObjectByTag("uw_weed", o, 1);
    vector v = GetPosition(o);
    while (GetIsObjectValid(w) && i < 4)
    {
        vector q = GetPosition(w);
        float x = q.x - v.x, y = q.y - v.y, r = sqrt(x * x + y * y);
        if (r > 1.8)
            return;
        if (z < q.z + GetLocalFloat(w, "uw_tall") && z > q.z - 1.0)
        {
            r = r < 0.05 ? 0.05 : r;
            DelayCommand(fDelay, UwSea_Bend(w, x / r, y / r, 12.0 + 26.0 * (1.0 - r / 1.8)));
        }
        w = GetNearestObjectByTag("uw_weed", o, ++i);
    }
}

/// Finds or drops the prey once a second. One that was hurt turns on whoever hurt it.
object UwSea_Hunt(object o, object oArea, float t)
{
    object p = GetLocalObject(o, "uws_prey");
    if (GetIsObjectValid(p) && (!UwSea_IsPrey(p, oArea) || UwSea_Distance(o, p) > 30.0))
    {
        DeleteLocalObject(o, "uws_prey");
        UwSea_Mode(o, UW_SEA_ROAM, 0.0);
        p = OBJECT_INVALID;
    }
    if (GetLocalInt(o, "uw_still"))
        return OBJECT_INVALID;
    int bShy = UwSea_F(o, "kr") == 0.0, nHP = GetCurrentHitPoints(o);
    object q = GetLastHostileActor(o);
    if (nHP < GetLocalInt(o, "uws_hp") && UwSea_IsPrey(q, oArea))
    {
        // Badly hurt, it may have had enough, once.
        if (bShy ||
            (t > UwSea_F(o, "fought") && nHP * 3 < GetMaxHitPoints(o) && !GetLocalInt(o, "uws_fled") && d2() == 1))
        {
            SetLocalInt(o, "uws_fled", TRUE);
            UwSea_Mode(o, UW_SEA_FLEE, 18.0);
        }
        else if (GetLocalInt(o, "uws_mode") <= UW_SEA_CIRCLE)
            UwSea_Mode(o, UW_SEA_CIRCLE, 1.0);
        p = q;
    }
    SetLocalInt(o, "uws_hp", nHP);
    q = UwSea_Foe(o, oArea);
    if (GetIsObjectValid(q))
    {
        // It stays with whoever fights it until one of them gives up.
        UwSea_S(o, "fought", t + 3.0);
        p = q;
        int m = GetLocalInt(o, "uws_mode");
        if (bShy)
            UwSea_Mode(o, UW_SEA_FLEE, 4.0);
        else if (m == UW_SEA_HOLD)
            UwSea_Meet(o, q, UW_SEA_BOUT);
        else if (m <= UW_SEA_CIRCLE || m == UW_SEA_FLEE)
            UwSea_Mode(o, UW_SEA_CHARGE, 9.0);
    }
    if (!GetIsObjectValid(p))
    {
        // Noticed when near in all three directions for a while; a swimmer on the surface is harder to see.
        int i = 1;
        q = GetNearestCreature(CREATURE_TYPE_PLAYER_CHAR, PLAYER_CHAR_IS_PC, o, i);
        while (GetIsObjectValid(q) && i < 5 && !UwSea_IsPrey(q, oArea))
            q = GetNearestCreature(CREATURE_TYPE_PLAYER_CHAR, PLAYER_CHAR_IS_PC, o, ++i);
        float fSee = bShy ? 6.5 : UwSea_DiverDepth(q) > -0.7 ? 11.0 : 16.0;
        int bSeen = UwSea_IsPrey(q, oArea) && UwSea_Distance(o, q) < fSee, n = GetLocalInt(o, "uws_seen");
        n = bSeen ? n + 1 : 0;
        SetLocalInt(o, "uws_seen", n);
        if (n >= (bShy ? 1 : 3) && t > UwSea_F(o, "sated") && (bShy || UwSea_Hunters(q) < 2))
        {
            p = q;
            UwSea_Mode(o, bShy ? UW_SEA_FLEE : UW_SEA_CIRCLE, bShy ? 7.0 : 6.0 + Random(50) / 10.0);
        }
    }
    SetLocalObject(o, "uws_prey", p);
    return p;
}

// Opens the jaws once. Its rest is what it always plays here, so the attack takes the rest's place for a second.
void UwSea_Jaws(object o)
{
    if (GetIsDead(o))
        return;
    // Our own (mksea.py): the stock bite rolls the head right over. It shakes with the teeth in.
    UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_ANIMATION_SPEED, "beat", 1.0, 0.01, 0.1);
    ReplaceObjectAnimation(o, "cpause1", "uwbite");
    UwSea_S(o, "jaws", UwSea_F(o, "t") + 1.6);
    DelayCommand(1.6, ReplaceObjectAnimation(o, "cpause1", ""));
}

/// Where o wants to go and how fast, by what it is doing. Returns the place, its z the depth; speed in sea_go.
vector UwSea_Will(object o, object p, float t)
{
    object oArea = OBJECT_SELF;
    int m = GetLocalInt(o, "uws_mode");
    float x = UwSea_F(o, "x"), y = UwSea_F(o, "y"), d = UwSea_F(o, "d"), v = UwSea_F(o, "kv"), fMax = UwSea_F(o, "km"),
          fLeft = UwSea_F(o, "until") - t;
    float r = UwSea_F(o, "kr"), fGo = v;
    vector g = Vector(UwSea_F(o, "gx"), UwSea_F(o, "gy"), UwSea_F(o, "gd"));
    int bPrey = GetIsObjectValid(p), bFought = bPrey && t < UwSea_F(o, "fought");
    vector w = bPrey ? GetPosition(p) : g;
    float pd = bPrey ? UwSea_DiverDepth(p) : 0.0, r3 = bPrey ? UwSea_Distance(o, p) : 99.0,
          fTo = VectorToAngle(Vector(w.x - x, w.y - y));
    float fOff = fabs(UwSea_Wrap(fTo - UwSea_F(o, "head"))),
          rFlat = GetDistanceBetweenLocations(Location(oArea, Vector(x, y), 0.0),
                                              Location(oArea, Vector(w.x, w.y), 0.0));
    if (GetLocalInt(o, "uw_still"))
        m = UW_SEA_ROAM;
    if (m == UW_SEA_CIRCLE && bPrey)
    {
        // Round it, a little closer each time, coming slowly to its depth.
        float f = fTo + 180.0 + 40.0 * GetLocalInt(o, "uws_way"), fIn = UwSea_Mid(r - (6.0 - fLeft) * 0.3, r * 0.7, r);
        g = Vector(w.x + fIn * cos(f), w.y + fIn * sin(f),
                   pd + UwSea_Mid(fLeft * 0.25, 0.0, 1.5) * (GetLocalInt(o, "uws_way") > 0 ? -1.0 : 0.6));
        fGo = v * 1.35;
        object q = GetLocalObject(p, "uws_turn");
        if (fLeft < 0.0 && (q == o || !GetIsObjectValid(q) || GetIsDead(q) || GetLocalObject(q, "uws_prey") != p ||
                            GetLocalInt(q, "uws_mode") != UW_SEA_CHARGE))
        {
            // One at a time comes for it.
            SetLocalObject(p, "uws_turn", o);
            UwSea_Mode(o, UW_SEA_CHARGE, 7.0);
        }
    }
    else if (m == UW_SEA_CHARGE && bPrey)
    {
        g = Vector(w.x, w.y, pd - UW_SEA_MIDDLE);
        fGo = fOff > 50.0 ? v : fMax;
        // Teeth, not the middle, come to the diver: it brakes over the last metre and a half.
        if (r3 < UwSea_F(o, "kn") + 2.2 && fabs(pd - UW_SEA_MIDDLE - d) < 1.0 && fOff < 60.0)
        {
            if (bFought)
                UwSea_Meet(o, p, UW_SEA_BOUT);
            else
                UwSea_Mode(o, UW_SEA_HOLD, 2.6);
            UwSea_S(o, "bite", t + 3.0);
            DelayCommand(0.5, UwSea_Jaws(o));
            DelayCommand(0.8, UwSea_Bite(o, p));
        }
        else if (bFought && r3 < 3.0)
            UwSea_Meet(o, p, UW_SEA_BOUT); // beside them already: it turns on the spot
        else if (fLeft < 0.0)
            UwSea_Mode(o, bFought ? UW_SEA_CHARGE : UW_SEA_CIRCLE, 3.0);
    }
    else if (m == UW_SEA_FIGHT && bPrey)
    {
        // Nose to nose in arm's reach (the engine's is about 4.6 m, and an attacker out of it twice without having moved
        // drops the order), a bite every three seconds. Who dives or rises takes the fight along.
        if (fabs(pd - UW_SEA_MIDDLE - UwSea_F(o, "fd")) > 1.3)
            UwSea_S(o, "fd", pd - UW_SEA_MIDDLE);
        g = Vector(w.x, w.y, UwSea_F(o, "fd"));
        fGo = UwSea_Mid((rFlat - UwSea_F(o, "kn") - 0.7) * 2.0, -0.6, 2.5) * (fOff > 60.0 ? 0.2 : 1.0);
        if (t > UwSea_F(o, "bite") && fOff < 40.0 && rFlat < UwSea_F(o, "kn") + 1.6)
        {
            UwSea_S(o, "bite", t + 3.0);
            UwSea_Jaws(o);
            DelayCommand(0.3, UwSea_Bite(o, p));
        }
        if (!bFought)
            UwSea_Mode(o, UW_SEA_HOLD, 0.0);
        else if (fLeft < 0.0)
        {
            int n = GetLocalInt(o, "uws_bouts") + 1;
            SetLocalInt(o, "uws_bouts", n);
            SetLocalInt(o, "uws_way", d2() == 1 ? 1 : -1);
            UwSea_Mode(o, n % 2 ? UW_SEA_ARC : UW_SEA_BREAK, n % 2 ? 5.0 : 4.5);
            float f = UwSea_F(o, "head") + 70.0 * GetLocalInt(o, "uws_way");
            UwSea_S(o, "gx", w.x + 14.0 * cos(f));
            UwSea_S(o, "gy", w.y + 14.0 * sin(f));
            UwSea_S(o, "gd", UwSea_F(o, "fd") + 0.8);
        }
    }
    else if (m == UW_SEA_ARC && bPrey)
    {
        float f = fTo + 180.0 + 55.0 * GetLocalInt(o, "uws_way");
        g = Vector(w.x + 3.3 * cos(f), w.y + 3.3 * sin(f), UwSea_F(o, "fd"));
        fOff = fabs(UwSea_Wrap(VectorToAngle(Vector(g.x - x, g.y - y)) - UwSea_F(o, "head")));
        fGo = 2.0 * UwSea_Mid(1.2 - fOff / 75.0, 0.15, 1.0);
        if (fLeft < 0.0)
            UwSea_Meet(o, p, UW_SEA_BOUT);
    }
    else if (m == UW_SEA_HOLD && bPrey)
    {
        g = Vector(w.x, w.y, pd - UW_SEA_MIDDLE);
        fGo = UwSea_Mid((r3 - UwSea_F(o, "kn") - 0.8) * 2.6, -0.8, fMax);
        if (fLeft < 0.0)
        {
            UwSea_Mode(o, UW_SEA_BREAK, 3.5 + Random(20) / 10.0);
            float f = UwSea_F(o, "head") + 65.0 * GetLocalInt(o, "uws_way"); // past them, not through
            UwSea_S(o, "gx", w.x + 18.0 * cos(f));
            UwSea_S(o, "gy", w.y + 18.0 * sin(f));
            UwSea_S(o, "gd", pd + (d2() == 1 ? 1.5 : -1.5));
        }
    }
    else if (m == UW_SEA_BREAK)
    {
        fGo = fMax * 0.6;
        // Out and round, never so far that who fights it loses it.
        if (bFought && (fLeft < 0.0 || rFlat > 6.5))
            UwSea_Mode(o, UW_SEA_CHARGE, 9.0);
        else if (fLeft < 0.0)
        {
            SetLocalInt(o, "uws_way", d2() == 1 ? 1 : -1);
            UwSea_Mode(o, bPrey ? UW_SEA_CIRCLE : UW_SEA_ROAM, 3.0 + Random(50) / 10.0);
        }
    }
    else if (m == UW_SEA_FLEE && bPrey && fLeft > 0.0)
    {
        g = Vector(x - 12.0 * cos(fTo), y - 12.0 * sin(fTo), d + (pd > d ? -1.5 : 1.0));
        fGo = bFought && r3 > 5.0 ? v * 0.7 : fMax * UwSea_Mid(fLeft / 4.0, 0.4, 1.0);
    }
    else if (m == UW_SEA_BREATHE)
    {
        g.z = 0.35; // a turtle's back out of the water
        if (fLeft < 0.0)
            UwSea_Mode(o, UW_SEA_ROAM, 0.0);
    }
    else
    {
        if (m != UW_SEA_ROAM)
        {
            UwSea_Mode(o, UW_SEA_ROAM, 0.0);
            DeleteLocalObject(o, "uws_prey");
            UwSea_S(o, "sated", t + 12.0);
        }
        float gx = g.x - x, gy = g.y - y;
        if (!GetLocalInt(o, "uw_still") && (fLeft < 0.0 || gx * gx + gy * gy < 9.0))
        {
            // Somewhere new within sight ahead, at a depth of its own choosing.
            int n;
            float fHome = UwSea_F(o, "home");
            for (n = 0; n < 8; n++)
            {
                float f = UwSea_F(o, "head") + (Random(41 + n * 40) - 20 - n * 20) * 1.0, k = 8.0 + Random(80) / 10.0;
                g = Vector(x + k * cos(f), y + k * sin(f), fHome + (Random(31) - 15) / 10.0);
                if (UwSea_Floor(oArea, g.x, g.y) < fHome - 0.5)
                    n = 9;
            }
            UwSea_S(o, "gx", g.x);
            UwSea_S(o, "gy", g.y);
            UwSea_S(o, "gd", g.z);
            UwSea_Mode(o, r == 0.0 && Random(5) == 0 ? UW_SEA_BREATHE : UW_SEA_ROAM, 14.0);
        }
        // Beats, then rests on the glide.
        fGo = v * (0.72 + 0.42 * sin(t * (r == 0.0 ? 80.0 : 38.0) + UwSea_F(o, "phase")));
        if (GetLocalInt(o, "uw_still"))
            fGo = 0.0;
    }
    UwSea_S(o, "go", fGo);
    return g;
}

void UwSea_Step(object o, float dt)
{
    float t = UwSea_F(o, "t") + dt, x = UwSea_F(o, "x"), y = UwSea_F(o, "y"), d = UwSea_F(o, "d");
    object oArea = OBJECT_SELF, p = GetLocalObject(o, "uws_prey");
    UwSea_S(o, "t", t);
    if (t > UwSea_F(o, "look"))
    {
        UwSea_S(o, "look", t + 1.0);
        p = UwSea_Hunt(o, oArea, t);
    }
    vector g = UwSea_Will(o, p, t);
    int m = GetLocalInt(o, "uws_mode"), bFace = m == UW_SEA_FIGHT || m == UW_SEA_ARC,
        bFast = m == UW_SEA_CHARGE || m == UW_SEA_FLEE || bFace;
    float fHead = UwSea_F(o, "head"), w = UwSea_F(o, "turn"), fPitch = UwSea_F(o, "pitch"), v = UwSea_F(o, "v"),
          fGo = UwSea_F(o, "go"), fMost = UwSea_F(o, "kw") * (bFast ? 1.5 : 1.0);
    float gx = g.x - x, gy = g.y - y, r = sqrt(gx * gx + gy * gy);

    // The bed here, soon and later, and what is left of the water above it.
    float k = 1.0 + v * 1.3, c = cos(fHead), s = sin(fHead), fRoom = UwSea_F(o, "kg"),
          fTop = m == UW_SEA_BREATHE       ? 0.35
                 : UwSea_F(o, "kr") > 0.0 ? UW_SEA_TOP
                                        : -0.4;
    float f0 = UwSea_Floor(oArea, x + c, y + s) + fRoom, f1 = UwSea_Floor(oArea, x + c * k, y + s * k) + fRoom,
          f2 = UwSea_Floor(oArea, x + c * k * 2.0, y + s * k * 2.0) + fRoom;
    float fLow = f0 > f1 ? f0 : f1;
    float fWant =
        r < 0.5 ? 0.0 : UwSea_Mid(UwSea_Wrap(VectorToAngle(Vector(gx, gy)) - fHead) * (bFast ? 2.0 : 1.0), -fMost, fMost);
    if (!bFace && (f1 > fTop - 0.5 || f2 > fTop - 0.3))
    {
        // Too shallow ahead: round to the deeper side, slower.
        float a = UwSea_Floor(oArea, x + k * 1.5 * cos(fHead + 60.0), y + k * 1.5 * sin(fHead + 60.0)),
              b = UwSea_Floor(oArea, x + k * 1.5 * cos(fHead - 60.0), y + k * 1.5 * sin(fHead - 60.0));
        float fSide = UwSea_F(o, "side");
        fSide = fSide != 0.0 ? fSide : fabs(a - b) < 0.3 ? (w >= 0.0 ? 1.0 : -1.0) : a < b ? 1.0 : -1.0;
        UwSea_S(o, "side", fSide);
        fWant = fSide * UwSea_F(o, "kw") * 1.6;
        fGo = f1 > fTop ? fGo * 0.55 : fGo * 0.8;
        if (m == UW_SEA_ROAM)
            UwSea_S(o, "until", t);
    }
    else
        UwSea_S(o, "side", 0.0);
    if (GetAppearanceType(o) == 448 && m != UW_SEA_CHARGE && m != UW_SEA_HOLD)
        fWant += 16.0 * cos(t * 75.0); // a hammerhead sweeps the bed from side to side
    w += UwSea_Mid(fWant - w, -fMost * 2.2 * dt, fMost * 2.2 * dt);
    fHead += w * dt;

    fGo = m == UW_SEA_HOLD || bFace ? fGo : fGo < 0.25 ? 0.25 : fGo;
    if (GetLocalInt(o, "uw_still"))
        fGo = 0.0;
    float fGain = UwSea_F(o, "kc") * (bFast ? 1.8 : 1.0), fLose = m == UW_SEA_HOLD ? 14.0 : bFace ? 5.0 : 0.6 + v * 0.35;
    v += UwSea_Mid(fGo - v, -fLose * dt, fGain * dt);

    // Nose towards the depth it wants; the glide levels out by itself as it gets there.
    // Upright from the strike until it is off again.
    int bUpright = bFace || m == UW_SEA_HOLD || (m == UW_SEA_BREAK && GetIsObjectValid(p) && UwSea_Distance(o, p) < 4.0);
    float fTo = UwSea_Mid(g.z, fLow > fTop ? fTop : fLow, fTop), fSteep = UwSea_F(o, "kp") * (m == UW_SEA_CHARGE ? 1.3
                                                                                          : bUpright      ? 0.6
                                                                                                          : 1.0);
    k = r * 0.5;
    k = k < 2.2 ? 2.2 : k > 6.0 ? 6.0 : k;
    float fUp = UwSea_Mid(atan((fTo - d) / k), -fSteep, fSteep);
    fPitch += UwSea_Mid((fUp - fPitch) * 1.0, -55.0 * dt, 55.0 * dt) * (bFast ? 0.7 : 0.4);
    x += v * dt * cos(fHead) * cos(fPitch);
    y += v * dt * sin(fHead) * cos(fPitch);
    if (m == UW_SEA_FIGHT)
    {
        // Sidles round whoever it faces.
        x += 0.3 * dt * GetLocalInt(o, "uws_way") * cos(fHead + 90.0);
        y += 0.3 * dt * GetLocalInt(o, "uws_way") * sin(fHead + 90.0);
    }
    d += (v < 0.8 && (m == UW_SEA_HOLD || bFace) ? UwSea_Mid(fTo - d, -0.8, 0.8) : v * sin(fPitch)) * dt;
    fLow = UwSea_Floor(oArea, x, y) + fRoom;
    d = d < fLow && fLow < fTop ? d + UwSea_Mid(fLow - d, 0.0, 2.0 * dt) : d;
    d = d > fTop && m != UW_SEA_BREATHE ? d - UwSea_Mid(d - fTop, 0.0, 1.0 * dt) : d;

    UwSea_S(o, "head", fHead);
    UwSea_S(o, "turn", w);
    UwSea_S(o, "v", v);
    UwSea_S(o, "pitch", fPitch);
    UwSea_S(o, "x", x);
    UwSea_S(o, "y", y);
    // What is on the screen now is two steps behind. The others are told how deep a diver is who faces it.
    float fFace = UwSea_F(o, "d1") + (UwSea_F(o, "kr") > 0.0 ? UW_SEA_MIDDLE : 0.0);
    fFace = fFace > 0.0 ? 0.0 : fFace;
    Uw_S(o, "d", fFace);
    Uw_S(o, "b", fFace);
    Uw_S(o, "n", 0.0);
    UwSea_S(o, "d1", UwSea_F(o, "d"));
    UwSea_S(o, "d", d);
    AssignCommand(o, JumpToLocation(Location(oArea, Vector(x, y, GetPosition(o).z), 90.0)));
    // Leans its back into the turn, never so far that pitch and roll together show its belly.
    float fLean = cos(bUpright ? 20.0 : bFast || m == UW_SEA_BREAK ? 33.0 : 22.0) / cos(fPitch);
    fLean = UwSea_Mid(fLean < 1.0 ? acos(fLean) : 0.0, 4.0, bUpright ? 8.0 : 34.0);
    fLean = UwSea_F(o, "lean") +
            UwSea_Mid(UwSea_Mid(-w * (0.35 + v * 0.12), -fLean, fLean) - UwSea_F(o, "lean"), -70.0 * dt, 70.0 * dt);
    UwSea_S(o, "lean", fLean);
    float fRoll = fLean;
    UwSea_Draw(o, Vector(x, y), UwSea_World(oArea, d), fHead, fPitch, fRoll);
    if (v > 0.8 && d < UwSea_Floor(oArea, x, y) + 4.0)
        UwSea_Wake(o, UwSea_World(oArea, d + UwSea_F(o, "kh")), 0.35);
    // The tail beats with the speed.
    float fBeat = UwSea_Mid(0.45 + v / UwSea_F(o, "kv") * 0.55 + (v < fGo ? 0.3 : 0.0), 0.4, 2.6);
    if (t > UwSea_F(o, "jaws"))
        UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_ANIMATION_SPEED, "beat", fBeat, 0.12, 0.6);
}

void UwSea_Shark(object oHome, location l);
void UwSea_Again(object oHome) { UwSea_Shark(oHome, UwSea_Place(oHome, UwSea_F(oHome, "depth"))); }

/// On the bed: over on its side, slowly.
void UwSea_Settle(object o, vector v, float fZ, float fHead, float fRoll)
{
    if (GetIsObjectValid(o))
        UwSea_Draw(o, v, fZ, fHead, 0.0, fRoll, 2.0, 2.0);
}

/// Dead: it coasts on, rolls belly up, sinks and comes to rest on the bed. All of it the client's own glides.
void UwSea_Die(object o)
{
    object oArea = GetArea(o);
    float x = UwSea_F(o, "x"), y = UwSea_F(o, "y"), d = UwSea_F(o, "d"), fHead = UwSea_F(o, "head"), v = UwSea_F(o, "v");
    v = v > 2.5 ? 2.5 : v;
    vector w = Vector(x + v * 0.8 * cos(fHead), y + v * 0.8 * sin(fHead));
    if (UwSea_Floor(oArea, w.x, w.y) > d)
        w = Vector(x, y);
    int bShark = UwSea_F(o, "kr") > 0.0;
    // A dead shark's own pose lies 70 degrees over.
    float fLow = UwSea_Floor(oArea, w.x, w.y) + (bShark ? -0.75 : 0.15), n = (d - fLow) / 0.55;
    n = n < 2.5 ? 2.5 : n;
    SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_ANIMATION_SPEED, 0.4);
    UwSea_Draw(o, w, UwSea_World(oArea, fLow), fHead + 14.0, -9.0, bShark ? 35.0 : 80.0, n, 2.6);
    DelayCommand(n - 0.2, UwSea_Settle(o, w, UwSea_World(oArea, fLow), fHead + 14.0, bShark ? 15.0 : 0.0));
    Uw_S(o, "b", fLow);
    Uw_S(o, "d", fLow);
}

/// One sea creature (OBJECT_SELF is the area, so its death doesn't end it). oHome: its waypoint.
void UwSea_Tick(object o, object oHome, int nClock)
{
    if (GetIsObjectValid(o) && Uw_Newer("shark", o, nClock, 0, 0.0, oHome))
        return;
    if (!GetIsObjectValid(o) || GetIsDead(o))
    {
        if (GetIsObjectValid(o))
        {
            UwSea_Die(o);
            AssignCommand(o, DelayCommand(UW_AGAIN - 5.0, SetIsDestroyable(TRUE)));
            DestroyObject(o, UW_AGAIN - 4.0);
        }
        DelayCommand(UW_AGAIN, UwSea_Again(oHome));
        return;
    }
    int nNow = GetMicrosecondCounter();
    float dt = UwSea_Mid((nNow - nClock) / 1000000.0, 0.05, 0.5);
    object p = GetNearestCreature(CREATURE_TYPE_PLAYER_CHAR, PLAYER_CHAR_IS_PC, o);
    if (!GetIsObjectValid(p) || GetDistanceBetween(o, p) > UW_SEA_NEAR)
    {
        DelayCommand(2.5, UwSea_Tick(o, oHome, nNow));
        return;
    }
    UwSea_Step(o, dt);
    DelayCommand(UW_SEA_BEAT, UwSea_Tick(o, oHome, nNow));
}

/// Puts the shark of a waypoint into the water.
void UwSea_Shark(object oHome, location l)
{
    object oArea = GetArea(oHome);
    float fDepth = UwSea_F(oHome, "depth"), fHead = IntToFloat(Random(360));
    string s = GetLocalString(oHome, "uw_resref");
    object o = CreateObject(OBJECT_TYPE_CREATURE, s == "" ? "nw_sharkmako" : s, l, FALSE, "uw_sea");
    if (!GetIsObjectValid(o))
    {
        Uw_Log("no creature " + s + " for a uw_shark waypoint in " + GetName(oArea));
        return;
    }
    vector v = GetPosition(o);
    int k;
    for (k = EVENT_SCRIPT_CREATURE_ON_HEARTBEAT; k <= EVENT_SCRIPT_CREATURE_ON_BLOCKED_BY_DOOR; k++)
        SetEventScript(o, k, "");
    ChangeToStandardFaction(o, STANDARD_FACTION_HOSTILE);
    AssignCommand(o, SetIsDestroyable(FALSE, FALSE, FALSE));
    k = UW_SHARK_HP + UW_SHARK_HP_LEVEL * GetHitDice(GetFirstPC());
    if (k > 0)
        ApplyEffectToObject(DURATION_TYPE_PERMANENT, EffectTemporaryHitpoints(k), o);
    // Nothing pushes it aside when it is put next to a diver.
    ApplyEffectToObject(DURATION_TYPE_PERMANENT, SupernaturalEffect(EffectCutsceneGhost()), o);
    // The game plays these when it is swung at, and the stock ones roll a shark right over.
    string sRolls = "cdodges cdodgelrcparryr cparryl cdamagescdamagelcdamager";
    for (k = 0; k < 7; k++)
    {
        s = GetSubString(sRolls, k * 8, 8);
        ReplaceObjectAnimation(o, GetStringLeft(s, FindSubString(s + " ", " ")), "uwflinch");
    }
    // Nobody trips or lulls it onto its back.
    ApplyEffectToObject(DURATION_TYPE_PERMANENT, SupernaturalEffect(EffectImmunity(IMMUNITY_TYPE_KNOCKDOWN)), o);
    ApplyEffectToObject(DURATION_TYPE_PERMANENT, SupernaturalEffect(EffectImmunity(IMMUNITY_TYPE_SLEEP)), o);
    // Its own attack, played by script: the engine's would walk it, turn it, and forget the depth.
    SetLocalInt(o, "uw_sea", TRUE);
    SetLocalInt(o, "uws_hp", GetCurrentHitPoints(o));
    SetLocalInt(o, "uws_way", d2() == 1 ? 1 : -1);
    Uw_S(o, "b", fDepth);
    Uw_S(o, "d", fDepth);
    UwSea_Manner(o, GetAppearanceType(o));
    if (GetLocalFloat(o, "uw_scale") > 0.0)
        SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_SCALE, GetLocalFloat(o, "uw_scale"));
    UwSea_S(o, "home", fDepth);
    UwSea_S(o, "phase", IntToFloat(Random(360)));
    UwSea_S(o, "x", v.x);
    UwSea_S(o, "y", v.y);
    UwSea_S(o, "d", fDepth);
    UwSea_S(o, "d1", fDepth);
    UwSea_S(o, "gx", v.x);
    UwSea_S(o, "gy", v.y);
    UwSea_S(o, "gd", fDepth);
    UwSea_S(o, "head", fHead);
    AssignCommand(o, SetFacing(90.0));
    UwSea_Draw(o, v, UwSea_World(oArea, fDepth), fHead, 0.0, 0.0, 0.01);
    AssignCommand(oArea, DelayCommand(0.1 + Random(25) / 100.0, UwSea_Tick(o, oHome, GetMicrosecondCounter())));
}

/// A placeable nobody can use, bump into or save. fZ is the world's.
object UwSea_Thing(object oArea, int nRow, vector v, float fFace, float fScale, string sTag)
{
    json j = TemplateToJson("plc_invisobj", RESTYPE_UTP), f = JsonObjectGet(j, "Appearance");
    j = JsonObjectSet(j, "Appearance", JsonObjectSet(f, "value", JsonInt(nRow)));
    object o = JsonToObject(j, Location(oArea, v, fFace));
    SetTag(o, sTag);
    SetUseableFlag(o, FALSE);
    SetPlotFlag(o, TRUE);
    if (fScale != 1.0)
        SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_SCALE, fScale);
    return o;
}

/// Who frightens the fish here: a diver, or a shark, within fNear in all three directions.
object UwSea_Fright(object oArea, float x, float y, float d, float fNear)
{
    int i = 1;
    location l = Location(oArea, Vector(x, y, UwSea_World(oArea, -8.0)), 0.0);
    object q = GetNearestObjectToLocation(OBJECT_TYPE_CREATURE, l, i);
    while (GetIsObjectValid(q) && i < 5 &&
           GetDistanceBetweenLocations(Location(oArea, Vector(x, y, GetPosition(q).z), 0.0), GetLocation(q)) < fNear)
    {
        int bSea = GetLocalInt(q, "uw_sea");
        if (!GetIsDead(q) && (bSea ? UwSea_F(q, "kr") > 0.0 : GetLocalInt(q, "uw_in")) &&
            fabs((bSea ? UwSea_F(q, "d") : UwSea_DiverDepth(q)) + 0.8 - d) < fNear * 0.8)
            return q;
        q = GetNearestObjectToLocation(OBJECT_TYPE_CREATURE, l, ++i);
    }
    return OBJECT_INVALID;
}

/// A shoal, twice a second: the whole of it glides and turns as one, the single fish are the model's own animations
/// (together, bursting apart, apart, gathering). Its d is the depth of its middle.
void UwSea_ShoalTick(object o, int nClock)
{
    if (!GetIsObjectValid(o) || Uw_Newer("shoal", o, nClock))
        return;
    object oArea = OBJECT_SELF;
    float x = UwSea_F(o, "x"), y = UwSea_F(o, "y"), d = UwSea_F(o, "d"), fHead = UwSea_F(o, "head"), w = UwSea_F(o, "turn"),
          v = UwSea_F(o, "v");
    int nNow = GetMicrosecondCounter();
    float dt = UwSea_Mid((nNow - nClock) / 1000000.0, 0.1, 0.8), t = UwSea_F(o, "t") + dt;
    location l = Location(oArea, Vector(x, y, UwSea_World(oArea, -8.0)), 0.0);
    object p = GetNearestCreatureToLocation(CREATURE_TYPE_PLAYER_CHAR, PLAYER_CHAR_IS_PC, l);
    if (!GetIsObjectValid(p) || GetDistanceBetweenLocations(GetLocation(p), l) > UW_SEA_NEAR)
    {
        DelayCommand(2.5, UwSea_ShoalTick(o, nNow));
        return;
    }
    UwSea_S(o, "t", t);
    int bApart = GetLocalInt(o, "uws_apart");
    object q = UwSea_Fright(oArea, x, y, d, bApart ? 4.6 : 3.4);
    float fWant, fGo = 0.55 + 0.2 * sin(t * 25.0), fDeep = UwSea_F(o, "home") + 0.7 * sin(t * 11.0 + UwSea_F(o, "phase"));
    if (GetIsObjectValid(q))
    {
        vector g = GetPosition(q);
        UwSea_S(o, "until", t + 2.5);
        fWant = UwSea_Mid(UwSea_Wrap(VectorToAngle(Vector(x - g.x, y - g.y)) - fHead), -90.0, 90.0);
        fGo = 2.0;
        if (!bApart)
        {
            SetLocalInt(o, "uws_apart", TRUE);
            AssignCommand(o, PlayAnimation(ANIMATION_PLACEABLE_ACTIVATE));
        }
    }
    else
    {
        if (bApart && t > UwSea_F(o, "until"))
        {
            DeleteLocalInt(o, "uws_apart");
            AssignCommand(o, PlayAnimation(ANIMATION_PLACEABLE_DEACTIVATE));
        }
        // Wanders, and never far from where it began.
        float hx = UwSea_F(o, "hx") - x, hy = UwSea_F(o, "hy") - y;
        fWant = hx * hx + hy * hy > 49.0 ? UwSea_Mid(UwSea_Wrap(VectorToAngle(Vector(hx, hy)) - fHead), -24.0, 24.0)
                                         : 20.0 * sin(t * 17.0 + UwSea_F(o, "phase")) + 9.0;
    }
    float fLow = UwSea_Floor(oArea, x + 3.0 * cos(fHead), y + 3.0 * sin(fHead)) + 0.9;
    if (fLow > -0.9)
    {
        float a = UwSea_Floor(oArea, x + 4.0 * cos(fHead + 70.0), y + 4.0 * sin(fHead + 70.0)),
              b = UwSea_Floor(oArea, x + 4.0 * cos(fHead - 70.0), y + 4.0 * sin(fHead - 70.0));
        fWant = a < b ? 70.0 : -70.0;
        fGo *= 0.6;
    }
    w += UwSea_Mid(fWant - w, -80.0 * dt, 80.0 * dt);
    fHead += w * dt;
    v += UwSea_Mid(fGo - v, -0.5 * dt, 3.0 * dt);
    x += v * dt * cos(fHead);
    y += v * dt * sin(fHead);
    float fHere = UwSea_Floor(oArea, x, y) + 0.8;
    fDeep = UwSea_Mid(fDeep, fHere > fLow ? fHere : fLow, -0.5);
    float fRise = UwSea_Mid((fDeep - d) * 0.5, -0.5, 0.5);
    d += fRise * dt;
    UwSea_S(o, "x", x);
    UwSea_S(o, "y", y);
    UwSea_S(o, "d", d);
    UwSea_S(o, "head", fHead);
    UwSea_S(o, "turn", w);
    UwSea_S(o, "v", v);
    vector c = GetPosition(o);
    UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_X, "tx", x - c.x, 0.01, 1.0);
    UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Y, "ty", y - c.y, 0.01, 1.0);
    UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, "tz", UwSea_World(oArea, d) - c.z, 0.01, 1.0);
    UwSea_Turn(o, OBJECT_VISUAL_TRANSFORM_ROTATE_X, "rx", fHead - 90.0, 0.4, 1.0); // X is the heading, see UwSea_Draw
    DelayCommand(0.5, UwSea_ShoalTick(o, nNow));
}

/// A shoal of kind 1 to 3 round a waypoint.
void UwSea_Fish(object oHome, int nKind)
{
    object oArea = GetArea(oHome);
    vector v = GetPosition(oHome);
    float fDepth = UwSea_F(oHome, "depth");
    object o = UwSea_Thing(oArea, UW_THING_FIRST + nKind - 1, Vector(v.x, v.y, UwSea_World(oArea, fDepth)), 90.0, 1.0, "uw_shoal");
    UwSea_S(o, "x", v.x);
    UwSea_S(o, "y", v.y);
    UwSea_S(o, "hx", v.x);
    UwSea_S(o, "hy", v.y);
    UwSea_S(o, "d", fDepth);
    UwSea_S(o, "home", fDepth);
    UwSea_S(o, "head", 90.0);
    UwSea_S(o, "phase", IntToFloat(Random(360)));
    AssignCommand(oArea, DelayCommand(0.1 + Random(40) / 100.0, UwSea_ShoalTick(o, GetMicrosecondCounter())));
}

/// The players push the weed aside too.
void UwSea_Divers()
{
    if (Uw_Newer("weed", OBJECT_SELF, 0))
        return;
    object p = GetFirstPC();
    while (GetIsObjectValid(p))
    {
        if (GetArea(p) == OBJECT_SELF && GetLocalInt(p, "uw_in"))
            UwSea_Wake(p, UwSea_World(OBJECT_SELF, UwSea_DiverDepth(p) + 0.6), 0.0);
        p = GetNextPC();
    }
    DelayCommand(0.4, UwSea_Divers());
}

/// Fills an area's sea from its waypoints, once a server run, when the first player comes.
void UwSea_Stock(object oArea)
{
    if (GetLocalInt(oArea, "uw_stock"))
        return;
    SetLocalInt(oArea, "uw_stock", TRUE);
    int n, nMost = GetLocalInt(oArea, "uw_max");
    nMost = nMost > 0 ? nMost : UW_MOST;
    object o = GetFirstObjectInArea(oArea, OBJECT_TYPE_WAYPOINT);
    while (GetIsObjectValid(o))
    {
        string s = GetTag(o);
        float d = GetLocalFloat(o, "uw_depth");
        UwSea_S(o, "depth", d < 0.0 ? d : -3.0);
        if (s == "uw_shark" && n++ < nMost)
            AssignCommand(oArea, DelayCommand(0.2 * n, UwSea_Again(o))); // a new object now would upset this loop
        else if (GetStringLeft(s, 7) == "uw_fish")
            AssignCommand(oArea, DelayCommand(0.2, UwSea_Fish(o, StringToInt(GetSubString(s, 7, 1)))));
        o = GetNextObjectInArea(oArea, OBJECT_TYPE_WAYPOINT);
    }
    o = GetFirstObjectInArea(oArea, OBJECT_TYPE_PLACEABLE);
    while (GetIsObjectValid(o))
    {
        float f = GetLocalFloat(o, "uw_scale");
        if (f > 0.0)
            SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_SCALE, f);
        o = GetNextObjectInArea(oArea, OBJECT_TYPE_PLACEABLE);
    }
    AssignCommand(oArea, DelayCommand(1.0, UwSea_Divers()));
}
