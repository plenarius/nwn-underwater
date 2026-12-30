// The demo module's OnPlayerChat: saying the name of a leap chooses it. How any module can do it: one local string.
void main()
{
    object p = GetPCChatSpeaker();
    string s = GetStringLowerCase(GetPCChatMessage());
    if (s != "dive" && s != "ball" && s != "pole" && s != "flail" && s != "none")
        return;
    SetLocalString(p, "uw_leap", s);
    SetPCChatMessage();
    SendMessageToPC(p, "How you leap from a height: " + s + ".");
}
