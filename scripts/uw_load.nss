/// @file   uw_load.nss
/// @brief  Starts nwn-underwater. The only line your module needs, in its OnModuleLoad script:
///           ExecuteScript("uw_load", GetModule());
///
/// What it starts is Pulse (uw_i_pulse).
#include "uw_i_pulse"

void Subscribe(string sEvent)
{
    NWNX_Events_SubscribeEvent(sEvent, "uw_event");
    NWNX_Events_ToggleDispatchListMode(sEvent, "uw_event", TRUE);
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
