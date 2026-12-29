/// @file   uw_event.nss
/// @brief  NWNX events of players in a diving area: keys, clicks on the water, fights, and leaving the game.
///
/// Subscribed by uw_load with dispatch lists, so nobody else in the module costs anything. OBJECT_SELF is the player.
#include "nwnx_events"
#include "uw_i_sea"

/// A click on open water lands on the floor far behind it: goes to about where the click met the swimmer's own level,
/// taking the camera to be behind them (the server isn't told where it is).
void Walk(object p)
{
    object oArea = GetArea(p);
    vector w = Vector(StringToFloat(NWNX_Events_GetEventData("POS_X")), StringToFloat(NWNX_Events_GetEventData("POS_Y")),
                      StringToFloat(NWNX_Events_GetEventData("POS_Z")));
    vector v = GetPosition(p);
    if (GetLocalInt(p, "uw_fly"))
    {
        NWNX_Events_SkipEvent();
        return;
    }
    if (GetSurfaceMaterial(Location(oArea, w, 0.0)) != UW_WATER)
        return;
    if (!Uw_OnWater(p))
        return; // from a ledge the client sends no click on the water: diving in is for the keys
    float fNear = sqrt((w.x - v.x) * (w.x - v.x) + (w.y - v.y) * (w.y - v.y));
    if (GetCurrentAction(p) == ACTION_ATTACKOBJECT && fNear < 0.8)
    {
        // In a fight the client sends Q and E as half-metre steps to the side, four a second.
        float f = VectorToAngle(Vector(w.x - v.x, w.y - v.y)) - GetFacing(p);
        f = f > 180.0 ? f - 360.0 : f < -180.0 ? f + 360.0 : f;
        if (fabs(f) > 45.0 && fabs(f) < 135.0)
        {
            NWNX_Events_SkipEvent();
            SetLocalInt(p, "uw_side", f > 0.0 ? UW_KEY_DOWN : UW_KEY_UP);
            SetLocalInt(p, "uw_sidet", TRUE);
            return;
        }
    }
    float d = Uw_F(p, "d"), fDown = Uw_Z(p) - UW_NECK + d - w.z, r = GetDistanceBetweenLocations(Location(oArea, Vector(v.x, v.y), 0.0), Location(oArea, Vector(w.x, w.y), 0.0));
    float hc = d < -1.0 ? 2.5 : 6.0, k = hc / (hc + (fDown < 0.0 ? 0.0 : fDown));
    float n = k * (r + 9.0) - 9.0;
    n = n < 4.0 ? 4.0 : n;
    if (n >= r)
        return;
    NWNX_Events_SkipEvent();
    location l = Location(oArea, Vector(v.x + (w.x - v.x) * n / r, v.y + (w.y - v.y) * n / r, v.z), 0.0);
    int bRun = StringToInt(NWNX_Events_GetEventData("RUN_TO_POINT"));
    AssignCommand(p, ClearAllActions(TRUE));
    AssignCommand(p, ActionMoveToLocation(l, bRun));
}

void main()
{
    object o = OBJECT_SELF;
    if (!Uw_IsArea(GetArea(o)))
        return;
    string s = NWNX_Events_GetCurrentEvent();
    if (s == UW_EV_WALK)
        Walk(o);
    else if (s == UW_EV_DRIVE)
    {
        int n = StringToInt(NWNX_Events_GetEventData("FLAGS"));
        SetLocalInt(GetModule(), "uw_drive", TRUE);
        SetLocalInt(o, "uw_keys", n);
        // In the water Q and E are down and up: no step to the side.
        if (GetLocalInt(o, "uw_fly") || (n & (UW_KEY_DOWN | UW_KEY_UP) && GetLocalInt(o, "uw_in")))
            NWNX_Events_SkipEvent();
    }
    else if (s == UW_EV_ATTACK)
        SetLocalObject(o, "uw_goal", StringToObject(NWNX_Events_GetEventData("TARGET")));
    else if (s == UW_EV_ROUND)
    {
        // Out of reach in depth: no round begins until Uw_Think has brought them together.
        object t = StringToObject(NWNX_Events_GetEventData("TARGET_OBJECT_ID"));
        if ((GetLocalInt(t, "uw_sea") || GetLocalInt(t, "uw_in")) && GetLocalInt(o, "uw_in") && !Uw_CanTouch(o, t) &&
            !GetWeaponRanged(GetItemInSlot(INVENTORY_SLOT_RIGHTHAND, o)))
        {
            NWNX_Events_SkipEvent();
            SetLocalObject(o, "uw_wait", t);
        }
    }
    else if (s == UW_EV_LEAVE)
    {
        // Or the character is saved sunk, and with the swim body.
        Uw_Clear(o);
        Uw_Body(o, FALSE);
        Uw_Cloak(o, FALSE);
        object oCloak = GetItemInSlot(INVENTORY_SLOT_CLOAK, o);
        if (GetLocalInt(oCloak, "uw_flip"))
            Uw_CloakBack(oCloak);
        Mark_Clear(o);
        High_Unlay(o);
        DeleteLocalInt(o, "uw_run");
    }
}
