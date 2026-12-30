/// @file   uw_load.nss
/// @brief  Starts nwn-underwater. The only line your module needs, in its OnModuleLoad script:
///           ExecuteScript("uw_load", GetModule());
///
/// Once a second it looks at the players: whoever is in a diving area gets their own loop (Uw_Tick), and whoever is out
/// of the water in a swim body gets their legs back.
#include "nwnx_core"
#include "nwnx_damage"
#include "uw_i_sea"

void Subscribe(string sEvent)
{
    NWNX_Events_SubscribeEvent(sEvent, "uw_event");
    NWNX_Events_ToggleDispatchListMode(sEvent, "uw_event", TRUE);
}

void Listen(object p, string sEvent) { NWNX_Events_AddObjectToDispatchList(sEvent, "uw_event", p); }

/// nLoad: which load began it. A test server can start newer scripts by deleting uw_loaded: the older pulse ends.
void Pulse(int nLoad)
{
    if (GetLocalInt(GetModule(), "uw_loads") != nLoad)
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

/// What is missing for diving, or "".
string Missing()
{
    if (!NWNXGetIsAvailable())
        return "NWNX:EE";
    string s;
    s += NWNX_Core_PluginExists("NWNX_Events") ? "" : " NWNX_Events";
    s += NWNX_Core_PluginExists("NWNX_Creature") ? "" : " NWNX_Creature";
    s += NWNX_Core_PluginExists("NWNX_Damage") ? "" : " NWNX_Damage";
    s += NWNX_Core_PluginExists("NWNX_Object") ? "" : " NWNX_Object";
    s += NWNX_Core_PluginExists("NWNX_Visibility") ? "" : " NWNX_Visibility";
    s += NWNX_Core_PluginExists("NWNX_Player") ? "" : " NWNX_Player";
    return s == "" ? "" : "the NWNX plugin(s)" + s;
}

void main()
{
    if (GetLocalInt(GetModule(), "uw_loaded"))
        return;
    SetLocalInt(GetModule(), "uw_loaded", TRUE);
    string s = Missing();
    if (s != "")
    {
        Uw_Log("diving is off, this server has not got " + s + ". See docs/install.md.");
        return;
    }
    Subscribe(UW_EV_WALK);
    Subscribe(UW_EV_DRIVE);
    Subscribe(UW_EV_ATTACK);
    Subscribe(UW_EV_ROUND);
    Subscribe(UW_EV_LEAVE);
    int nLoad = GetLocalInt(GetModule(), "uw_loads") + 1;
    SetLocalInt(GetModule(), "uw_loads", nLoad);
    DeleteLocalInt(GetModule(), "uw_boot");
    Uw_Log("ready");
    AssignCommand(GetModule(), DelayCommand(1.0, Pulse(nLoad)));
}
