/// @file   uw_i_pulse.nss
/// @brief  Diving: once a second it looks at the players. Whoever is in a diving area gets their own loop (Uw_Tick), and
///         whoever is out of the water in a swim body gets their legs back. uw_load starts it.

#include "nwnx_core"
#include "nwnx_damage"
#include "uw_i_sea"

void Listen(object p, string sEvent) { NWNX_Events_AddObjectToDispatchList(sEvent, "uw_event", p); }

/// nLoad: which load began it. A test server can start newer scripts by deleting uw_loaded: the older pulse ends.
void Pulse(int nLoad)
{
    if (GetLocalInt(GetModule(), "uw_loads") != nLoad)
        return;
    if (Uw_Newer("pulse", GetModule(), 0, nLoad))
        return;
    DelayCommand(1.0, Pulse(nLoad));
    object p = GetFirstPC();
    while (GetIsObjectValid(p))
    {
        object oArea = GetArea(p);
        if (GetIsObjectValid(oArea) && !GetIsDM(p) && !GetIsDMPossessed(p))
        {
            // The server stopped while they were in the air.
            if (GetLocalInt(p, "uw_fly") && GetLocalInt(p, "uw_run") != Uw_Run())
                Uw_Clear(p);
            if (!GetLocalInt(p, "uw_in"))
                Uw_Legs(p);
            if (Uw_IsArea(oArea) && GetLocalInt(p, "uw_run") != Uw_Run())
            {
                UwSea_Stock(oArea);
                Listen(p, UW_EV_WALK);
                Listen(p, UW_EV_DRIVE);
                Listen(p, UW_EV_ATTACK);
                Listen(p, UW_EV_ROUND);
                Listen(p, UW_EV_LEAVE);
                NWNX_Damage_SetAttackEventScript("uw_hit", p);
                Uw_Start(p);
            }
        }
        p = GetNextPC();
    }
}
