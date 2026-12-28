/// @file   uw_hit.nss
/// @brief  A diver's blow at something that got too deep or too high for it misses (NWNX_Damage's attack event).
#include "nwnx_damage"
#include "uw_i_sea"

void main()
{
    struct NWNX_Damage_AttackEventData e = NWNX_Damage_GetAttackEventData();
    object o = OBJECT_SELF;
    if (!(GetLocalInt(e.oTarget, "uw_sea") || GetLocalInt(e.oTarget, "uw_in")) || !GetLocalInt(o, "uw_in") ||
        e.bRangedAttack || Uw_CanTouch(o, e.oTarget))
        return;
    e.iAttackResult = 4; // a miss
    NWNX_Damage_SetAttackEventData(e);
}
