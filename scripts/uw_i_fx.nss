/// @file   uw_i_fx.nss
/// @brief  Diving: what is seen and heard of a diver: splash, bubbles, blood, silt, sound. Included by uw_i_main.
///
/// Light by depth is the shaders' own work (inc_uw_water); only the water left on the glass after a dive is told to
/// them from here, in the slot's z and w. Effects on a creature follow it to its drawn depth by themselves; those at a
/// place get that place's height. Rows and models: fx/mkfx.py.

#include "uw_c_config"
#include "nwnx_player"
const int UW_FX_SPLASH_SMALL = 0;
const int UW_FX_SPLASH_LARGE = 1;
const int UW_FX_SURFACE = 2;
const int UW_FX_BREATH = 3;
const int UW_FX_TRAIL = 4;
const int UW_FX_BURST = 5;
const int UW_FX_BLOOD = 6;
const int UW_FX_SILT = 7;
const int UW_FX_DRIP = 8;
const int UW_FX_WAKE = 9;

const float UW_FX_UNDER = -0.35; // from here the head is under
const float UW_FX_FAST = 3.4;    // m/s that leave a trail

float Uw_Bed(object oArea, float x, float y);
float Uw_Z(object o);

float UwFx_F(object o, string s) { return GetLocalFloat(o, "uwf_" + s); }
int UwFx_I(object o, string s) { return GetLocalInt(o, "uwf_" + s); }

void UwFx_On(object o, int nRow) { ApplyEffectToObject(DURATION_TYPE_INSTANT, EffectVisualEffect(UW_FX_FIRST + nRow), o); }

void UwFx_At(object oArea, float x, float y, float z, int nRow)
{
    ApplyEffectAtLocation(DURATION_TYPE_INSTANT, EffectVisualEffect(UW_FX_FIRST + nRow), Location(oArea, Vector(x, y, z), 0.0));
}

/// At a diver's own body, fUp over its middle (0.4: the mouth) and up to 0.6 m ahead when swimming. Not on the body: an
/// effect there hangs from where a standing figure would be, most of a metre too high.
void UwFx_Diver(object p, float fDepth, float fUp, int nRow)
{
    vector v = GetPosition(p);
    float f = UwFx_F(p, "v") / 5.0, a = GetFacing(p);
    f = f > 0.6 ? 0.6 : f;
    UwFx_At(GetArea(p), v.x + f * cos(a), v.y + f * sin(a), Uw_Z(p) + fDepth - 0.45 + fUp, nRow);
}

/// s from o, to everyone near enough to hear it. Not PlaySound: that waits in o's queue, so a swimmer's sounds came only
/// when they stopped.
void UwFx_Sound(object o, string s)
{
    object oArea = GetArea(o), p = GetFirstPC();
    while (GetIsObjectValid(p))
    {
        if (GetArea(p) == oArea && GetDistanceBetween(p, o) < 40.0)
            NWNX_Player_PlaySound(p, s, o);
        p = GetNextPC();
    }
}

/// Where o's feet are drawn.
float UwFx_Feet(object o) { return GetPosition(o).z + GetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, TRUE); }

int UwFx_Bleeds(object o)
{
    int nRace = GetRacialType(o);
    return nRace != RACIAL_TYPE_UNDEAD && nRace != RACIAL_TYPE_CONSTRUCT
        && Get2DAString("appearance", "BLOODCOLR", GetAppearanceType(o)) == "R";
}

/// TRUE when o has lost hit points since the last look; a creature bleeds here, from whichever player's tick sees it first.
int UwFx_Hurt(object o)
{
    int n = GetCurrentHitPoints(o), nWas = UwFx_I(o, "hp");
    if (!GetIsPC(o)) // the sea's own have most of theirs as temporary ones
    {
        effect e = GetFirstEffect(o);
        while (GetIsEffectValid(e))
        {
            if (GetEffectType(e) == EFFECT_TYPE_TEMPORARY_HITPOINTS)
                n += GetEffectInteger(e, 0);
            e = GetNextEffect(o);
        }
    }
    if (n == nWas)
        return FALSE;
    SetLocalInt(o, "uwf_hp", n);
    if (nWas == 0 || n > nWas)
        return FALSE;
    if (!GetIsPC(o) && UwFx_Bleeds(o))
        UwFx_On(o, UW_FX_BLOOD);
    return TRUE;
}

/// Silt where something moves on the bed or has just come down on it; at most one puff a creature every 0.8 s.
void UwFx_Silt(object o)
{
    vector v = GetPosition(o);
    float fBed = Uw_Bed(GetArea(o), v.x, v.y), fFeet = UwFx_Feet(o), fOver = fFeet - fBed;
    float dx = v.x - UwFx_F(o, "sx"), dy = v.y - UwFx_F(o, "sy");
    int bWas = UwFx_I(o, "bed"), bNow = fOver < 0.8 && fBed < Uw_Z(o) - 1.0;
    SetLocalFloat(o, "uwf_sx", v.x);
    SetLocalFloat(o, "uwf_sy", v.y);
    SetLocalInt(o, "uwf_bed", bNow);
    if (!bNow || (bWas && dx * dx + dy * dy < 0.15) || UwFx_I(o, "silt"))
        return;
    SetLocalInt(o, "uwf_silt", TRUE);
    DelayCommand(0.8, DeleteLocalInt(o, "uwf_silt"));
    UwFx_At(GetArea(o), v.x, v.y, (fFeet > fBed ? fFeet : fBed) + 0.1, UW_FX_SILT);
}

/// The hush of the deep, for p alone. A fade under way swallows the next one, so never two within a second.
void UwFx_Hush(object p, int bUnder, int nTick)
{
    if (UwFx_I(p, "hush") == bUnder || nTick < UwFx_I(p, "hush_t"))
        return;
    SetLocalInt(p, "uwf_hush", bUnder);
    SetLocalInt(p, "uwf_hush_t", nTick + 10);
    if (bUnder)
        StartAudioStream(p, UW_AUDIO, "uwf_under", TRUE, 0.5, -1.0, 0.8);
    else
        StopAudioStream(p, UW_AUDIO, 0.6);
}

/// Water on p's glass: fWet = metres deep * 10 + speed up / 10 (0.0: dry), fSince = seconds at the surface.
void UwFx_Glass(object p, float fWet, float fSince)
{
    SetShaderUniformVec(p, Uw_Slot(), Uw_Z(p), 1.0, fWet, fSince);
}

/// Ten times a second for a player in the water: fDepth under the surface (0.0 swimming on it, negative below), fRise
/// the speed up (+) or down (-) in m/s, nTick counts up.
void UwFx_Tick(object p, float fDepth, float fRise, int nTick)
{
    object oArea = GetArea(p);
    vector v = GetPosition(p);
    if (!UwFx_I(p, "in"))
    {
        SetLocalInt(p, "uwf_in", TRUE);
        SetLocalInt(p, "uwf_hp", GetCurrentHitPoints(p));
        SetLocalFloat(p, "uwf_x", v.x);
        SetLocalFloat(p, "uwf_y", v.y);
        SetLocalFloat(p, "uwf_d", fDepth);
    }
    float fWas = UwFx_F(p, "d"), dx = v.x - UwFx_F(p, "x"), dy = v.y - UwFx_F(p, "y");
    float fSpeed = sqrt(dx * dx + dy * dy) * 10.0;
    fSpeed = fSpeed > 12.0 ? 0.0 : sqrt(fSpeed * fSpeed + fRise * fRise);
    fSpeed = UwFx_F(p, "v") * 0.6 + fSpeed * 0.4;
    SetLocalFloat(p, "uwf_v", fSpeed);
    SetLocalFloat(p, "uwf_x", v.x);
    SetLocalFloat(p, "uwf_y", v.y);
    SetLocalFloat(p, "uwf_d", fDepth);
    float fDeep = UwFx_F(p, "deep");
    if (fDepth < fDeep)
    {
        fDeep = fDepth;
        SetLocalFloat(p, "uwf_deep", fDeep);
    }

    // Where the head will be when the client shows it: an effect needs about 0.25 s to get there and be seen.
    fDepth += fRise * 0.25;
    SetLocalFloat(p, "uwf_d", fDepth);
    int bUnder = fDepth < UW_FX_UNDER;
    if (bUnder && fWas >= UW_FX_UNDER)
    {
        int bFast = fRise < -1.6;
        UwFx_At(oArea, v.x, v.y, Uw_Z(p), bFast ? UW_FX_SPLASH_LARGE : UW_FX_SPLASH_SMALL);
        UwFx_Sound(p, bFast ? "uwf_dive" : "uwf_duck");
        SetLocalInt(p, "uwf_plunge", bFast ? nTick + 3 : 0);
        SetLocalInt(p, "uwf_next", nTick + 25);
        DeleteLocalInt(p, "uwf_top");
    }
    else if (!bUnder && fWas < UW_FX_UNDER)
    {
        if (fDeep < -1.0)
        {
            UwFx_At(oArea, v.x, v.y, Uw_Z(p), UW_FX_SURFACE);
            UwFx_Sound(p, "uwf_rise");
            DelayCommand(0.3, UwFx_On(p, UW_FX_DRIP));
        }
        else
            UwFx_At(oArea, v.x, v.y, Uw_Z(p), UW_FX_SPLASH_SMALL);
    }
    UwFx_Hush(p, bUnder, nTick);

    // The glass: sent while p comes up and for as long as water may still run down it (the camera can be metres higher).
    if (fDeep < -1.0 && (fRise > 0.2 || UwFx_I(p, "wet")))
    {
        float fV = UwFx_F(p, "up");
        if (fRise > 0.2)
            fV = fV == 0.0 ? fRise : fV * 0.8 + fRise * 0.2;
        SetLocalFloat(p, "uwf_up", fV);
        SetLocalInt(p, "uwf_wet", TRUE);
        int nTop = UwFx_I(p, "top");
        if (nTop == 0 && fDepth > -0.05)
        {
            nTop = nTick;
            SetLocalInt(p, "uwf_top", nTop);
        }
        float fSince = nTop > 0 ? (nTick - nTop) * 0.1 : fDepth / (fV < 0.3 ? 0.3 : fV);
        if (fSince > 2.6 || (nTop == 0 && fRise < -0.2))
        {
            UwFx_Glass(p, 0.0, 0.0);
            DeleteLocalInt(p, "uwf_wet");
            DeleteLocalFloat(p, "uwf_up");
            if (nTop > 0)
                DeleteLocalFloat(p, "uwf_deep");
        }
        else
            UwFx_Glass(p, IntToFloat(FloatToInt(-fDeep * 10.0)) + (fV > 9.0 ? 0.9 : fV / 10.0), nTop > 0 ? fSince : 0.0);
    }

    if (UwFx_Hurt(p) && bUnder)
    {
        UwFx_Diver(p, fDepth, 0.2, UW_FX_BURST);
        if (UwFx_Bleeds(p))
            UwFx_Diver(p, fDepth, 0.3, UW_FX_BLOOD);
        UwFx_Sound(p, "uwf_bub3");
        SetLocalInt(p, "uwf_next", nTick + 30);
    }
    object o = GetAttackTarget(p);
    if (GetIsObjectValid(o))
        UwFx_Hurt(o);

    // A stroke's sound, for as long as they swim: a beat, not the animation's own strokes, which the server isn't told of.
    if (fSpeed > 1.0 && nTick >= UwFx_I(p, "stroke"))
    {
        SetLocalInt(p, "uwf_stroke", nTick + (bUnder ? 13 : 14));
        UwFx_Sound(p, bUnder ? "uwf_stroke" : "uwf_top");
    }
    if (!bUnder && nTick % (fSpeed > 1.0 ? 4 : 14) == 0)
        UwFx_At(oArea, v.x, v.y, Uw_Z(p), UW_FX_WAKE);
    if (bUnder)
    {
        int nPlunge = UwFx_I(p, "plunge");
        if (nPlunge > 0 && nTick >= nPlunge)
        {
            DeleteLocalInt(p, "uwf_plunge");
            UwFx_Diver(p, fDepth, 0.0, UW_FX_BURST);
            UwFx_Sound(p, "uwf_plunge");
        }
        if (fSpeed > UW_FX_FAST && nTick % 5 == 0)
            UwFx_Diver(p, fDepth, 0.0, UW_FX_TRAIL);
        if (nTick >= UwFx_I(p, "next"))
        {
            SetLocalInt(p, "uwf_next", nTick + 32 + Random(30));
            UwFx_Diver(p, fDepth, 0.4, UW_FX_BREATH);
            UwFx_Sound(p, "uwf_bub" + IntToString(1 + Random(2)));
        }
    }
    if (nTick % 4 == 0)
    {
        if (bUnder)
            UwFx_Silt(p);
        int i;
        for (i = 1; i <= 5; i++)
        {
            o = GetNearestObject(OBJECT_TYPE_CREATURE, p, i);
            if (!GetIsObjectValid(o) || GetDistanceBetween(p, o) > 22.0)
                break;
            if (!GetIsPC(o))
                UwFx_Silt(o);
        }
    }
}

/// p has left the water, the area or the living.
void UwFx_Clear(object p)
{
    if (UwFx_I(p, "hush"))
        StopAudioStream(p, UW_AUDIO, 0.4);
    if (UwFx_I(p, "wet"))
        UwFx_Glass(p, 0.0, 0.0);
    string s = "x,y,d,v,deep,up,sx,sy,";
    while (s != "")
    {
        int k = FindSubString(s, ",");
        DeleteLocalFloat(p, "uwf_" + GetStringLeft(s, k));
        s = GetSubString(s, k + 1, 99);
    }
    s = "in,hp,hush,hush_t,plunge,next,stroke,top,wet,bed,silt,";
    while (s != "")
    {
        int k = FindSubString(s, ",");
        DeleteLocalInt(p, "uwf_" + GetStringLeft(s, k));
        s = GetSubString(s, k + 1, 99);
    }
}
