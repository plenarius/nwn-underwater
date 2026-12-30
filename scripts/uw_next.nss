/// @file   uw_next.nss
/// @brief  Goes on with one of diving's loops after its scripts were changed under a running server: the old loop runs
///         this and ends (Uw_Newer), so there is always one, and it is the new one. OBJECT_SELF is the loop's own.
#include "uw_i_pulse"

void main()
{
    object o = StringToObject(GetScriptParam("o"));
    string s = GetScriptParam("loop");
    int i = StringToInt(GetScriptParam("i")), nClock = StringToInt(GetScriptParam("clock"));
    SetLocalInt(o, "uw_code", GetLocalInt(GetModule(), "scripts_changed"));
    if (s == "pulse")
    {
        Uw_Log("goes on with the changed scripts");
        Pulse(i);
    }
    else if (s == "diver")
        Uw_Tick(i, StringToFloat(GetScriptParam("t")), nClock);
    else if (s == "shark")
        UwSea_Tick(o, StringToObject(GetScriptParam("home")), nClock);
    else if (s == "shoal")
        UwSea_ShoalTick(o, nClock);
    else if (s == "weed")
        UwSea_Divers();
}
