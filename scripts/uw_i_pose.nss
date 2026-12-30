/// @file   uw_i_pose.nss
/// @brief  How a swimmer moves: swaps the swim body's walk, run and standing pause for one of the dv_ animations.
///
/// Only for the swim body (phenotypes 45 and 87): no other body has the dv_ animations. The engine keeps the swaps on
/// the creature, sends them to every client that sees it, and saves them with a character, so "none" must be set
/// before the body goes back to its legs, and before a combat or walk style is put on (they use the same names).

const string UW_POSE = "uw_anim"; // not uw_pose, which uw_i_main keeps for itself

void UwPose_Swap(object o, string sStill, string sWalk, string sRun)
{
    ReplaceObjectAnimation(o, "pause1", sStill);
    ReplaceObjectAnimation(o, "walk", sWalk);
    ReplaceObjectAnimation(o, "run", sRun);
}

/// surface: the swim body's own; tread: upright and still, swimming level if it does move; swim: level; down: head
/// first; up: kicking up; dash: level, at a run; none: everything put back. Cheap to call often: only a change
/// does anything.
void UwPose_Set(object o, string sPose)
{
    if (sPose == "none" || sPose == "surface")
        sPose = "";
    if (GetLocalString(o, UW_POSE) == sPose)
        return;
    if (sPose == "")
    {
        // A name for itself puts it back on every client; an empty one was seen not to.
        UwPose_Swap(o, "pause1", "walk", "run");
        DeleteLocalString(o, UW_POSE);
        return;
    }
    SetLocalString(o, UW_POSE, sPose);
    // The gait picks the stroke: breast stroke at a walk, dolphin kick at a run.
    if (sPose == "tread")
        UwPose_Swap(o, "dv_idle", "dv_swim", "dv_dash");
    else if (sPose == "swim" || sPose == "dash")
        UwPose_Swap(o, "dv_" + sPose, "dv_swim", "dv_dash");
    else
        UwPose_Swap(o, "dv_" + sPose, "dv_" + sPose, "dv_" + sPose);
}

/// How far the code tilts the body in the poses "down" and "up", nose down plus: both animations lie level.
/// The tilt goes on ROTATE_Y with its sign turned (there plus lifts the nose); ROTATE_X turns the body, ROTATE_Z rolls it.
float UwPose_Lean(object o, string sPose)
{
    return sPose == "down" ? 80.0 : -75.0;
}

/// Ends a tilt for good; call it once the smooth turn back to level is over. The client keeps each axis's last smoothed
/// change and plays it again from its start whenever the body moves or any axis is set. Only another value, set without
/// smoothing, clears it. So a height that was changed smoothly must be settled the same way.
void UwPose_Level(object o)
{
    SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_ROTATE_Y, 0.01);
}
