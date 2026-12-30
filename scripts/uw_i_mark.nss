/// @file   uw_i_mark.nss
/// @brief  Shows an edge to dive from: two glowing feet where to stand, and a ring on the water where the dive comes down.
///
/// Only the player it is meant for sees them. Models, materials and shaders: uwm_*. Included by uw_i_high.

const float UW_MARK_FAR = 9.0;   // how far off an edge is looked for
const float UW_MARK_LOSE = 12.0; // how far off its mark goes out
const float UW_MARK_RING = 0.5;  // the ring's size with the player at the edge

void Mark_Glide(object o, int nWhat, float fTo, float fTime, int nCurve = OBJECT_VISUAL_TRANSFORM_LERP_EASE_OUT)
{
    SetObjectVisualTransform(o, nWhat, fTo, nCurve, fTime);
}

/// A mark's part for p's eyes only, unseen until it grows.
object Mark_Make(object p, int nRow, vector v, float fWay)
{
    json j = TemplateToJson("plc_invisobj", RESTYPE_UTP);
    j = JsonObjectSet(j, "Appearance", JsonObjectSet(JsonObjectSet(JsonObject(), "type", JsonString("dword")), "value", JsonInt(nRow)));
    object o = JsonToObject(j, Location(GetArea(p), v, fWay));
    NWNX_Visibility_SetVisibilityOverride(OBJECT_INVALID, o, NWNX_VISIBILITY_HIDDEN);
    NWNX_Visibility_SetVisibilityOverride(p, o, NWNX_VISIBILITY_VISIBLE);
    SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_SCALE, 0.05);
    SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Z, 0.06);
    return o;
}

/// Takes a part away: grown to fTo in fTime.
void Mark_Drop(object p, string sPart, float fTo, float fTime)
{
    object o = GetLocalObject(p, sPart);
    DeleteLocalObject(p, sPart);
    if (!GetIsObjectValid(o))
        return;
    Mark_Glide(o, OBJECT_VISUAL_TRANSFORM_SCALE, fTo, fTime);
    DestroyObject(o, fTime);
}

void Mark_Clear(object p)
{
    Mark_Drop(p, "uw_feet", 0.05, 0.4);
    Mark_Drop(p, "uw_ring", 0.05, 0.4);
}

/// The leap: the feet have done their work, and the ring closes in on the diver.
void Mark_Leap(object p, float fTime)
{
    Mark_Drop(p, "uw_feet", 0.05, 0.5);
    Mark_Glide(GetLocalObject(p, "uw_ring"), OBJECT_VISUAL_TRANSFORM_SCALE, 0.28, fTime, OBJECT_VISUAL_TRANSFORM_LERP_LINEAR);
}

void Mark_Fade(object o, float f)
{
    if (GetIsObjectValid(o))
        SetMaterialShaderUniformVec4(o, "uwm_ring", "uwmShow", f);
}

/// The splash: the ring bursts.
void Mark_Splash(object p)
{
    object o = GetLocalObject(p, "uw_ring");
    int i;
    for (i = 1; i < 8; i++)
        DelayCommand(0.08 * i, Mark_Fade(o, 1.0 - 0.14 * i));
    Mark_Drop(p, "uw_ring", 1.9, 0.7);
}

int High_Edge(object p, float fWay, float fFar);
int High_LookAt(object p, vector v, float fWay);
int High_Walkable(int nMaterial);

/// The slope over 0.6 m, in degrees.
float Mark_Tilt(float f) { return Uw_Mid(atan(f / 0.6), -35.0, 35.0); }

/// The very brink ahead of w, and the feet's lean with the ground there.
void Mark_Feet(object p, vector w, float fWay)
{
    object oArea = GetArea(p);
    vector u = AngleToVector(fWay), b = w, c;
    float r;
    for (r = 0.1; r < 0.9; r += 0.1)
    {
        c = w + u * r;
        location l = Location(oArea, c, 0.0);
        c.z = GetGroundHeight(l);
        if (c.z < w.z - 0.15 - 0.8 * r || !High_Walkable(GetSurfaceMaterial(l)))
            break;
        b = c;
    }
    b = b - u * 0.05;
    b.z = GetGroundHeight(Location(oArea, b, 0.0));
    vector s = AngleToVector(fWay - 90.0), f = b + u * 0.3, k = b - u * 0.3, x = b + s * 0.3, y = b - s * 0.3;
    object o = Mark_Make(p, UW_MARK_FIRST, b, fWay);
    SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_ROTATE_Y, -Mark_Tilt(GetGroundHeight(Location(oArea, f, 0.0)) - GetGroundHeight(Location(oArea, k, 0.0))));
    SetObjectVisualTransform(o, OBJECT_VISUAL_TRANSFORM_ROTATE_X, Mark_Tilt(GetGroundHeight(Location(oArea, y, 0.0)) - GetGroundHeight(Location(oArea, x, 0.0))));
    DelayCommand(0.2, Mark_Glide(o, OBJECT_VISUAL_TRANSFORM_SCALE, 1.0, 0.5));
    SetLocalObject(p, "uw_feet", o);
}

/// On land, ten times a second.
void Mark_Watch(object p)
{
    object oFeet = GetLocalObject(p, "uw_feet"), oRing = GetLocalObject(p, "uw_ring");
    vector v = GetPosition(p), b = GetPosition(oFeet), w;
    int n = (GetLocalInt(p, "uw_markn") + 1) % 5, bOn = GetIsObjectValid(oFeet);
    SetLocalInt(p, "uw_markn", n);
    float fWay = GetFacing(p), fFar = VectorMagnitude(Vector(b.x - v.x, b.y - v.y));
    if (bOn && (fFar > UW_MARK_LOSE || GetArea(oFeet) != GetArea(p) || GetIsInCombat(p) || GetIsDead(p) || v.z - Uw_Z(p) < UW_LOW))
    {
        Mark_Clear(p);
        return;
    }
    // Straight ahead, and to the sides as long as nothing is found.
    if (n > 0 && !bOn)
        fWay += n == 1 ? 20.0 : n == 2 ? -20.0 : n == 3 ? 40.0 : -40.0;
    if ((n == 0 || !bOn) && High_Edge(p, fWay, UW_MARK_FAR))
    {
        w = GetPositionFromLocation(GetLocalLocation(p, "uw_brink"));
        if (!bOn || VectorMagnitude(Vector(w.x - b.x, w.y - b.y)) > 1.8)
        {
            Mark_Clear(p);
            Mark_Feet(p, w, fWay);
            w = GetPositionFromLocation(GetLocalLocation(p, "uw_land"));
            w.z = Uw_Z(p);
            oRing = Mark_Make(p, UW_MARK_FIRST + 1, w, 90.0); // facing north its own x and y are the map's
            SetLocalObject(p, "uw_ring", oRing);
            SetLocalFloat(oRing, "size", 0.05);
            return;
        }
    }
    if (!bOn || n % 3)
        return;
    // The ring: tighter the nearer they are, and at the edge right where the dive would end.
    float f = UW_MARK_RING + (1.0 - UW_MARK_RING) * Uw_Mid((fFar - 0.8) / 7.0, 0.0, 1.0);
    if (fabs(f - GetLocalFloat(oRing, "size")) > 0.03)
    {
        SetLocalFloat(oRing, "size", f);
        Mark_Glide(oRing, OBJECT_VISUAL_TRANSFORM_SCALE, f, 0.45, OBJECT_VISUAL_TRANSFORM_LERP_LINEAR);
    }
    if (fFar < 1.6 && High_LookAt(p, v, GetFacing(p)))
    {
        w = GetPositionFromLocation(GetLocalLocation(p, "uw_land")) - GetPosition(oRing);
        if (fabs(w.x - GetLocalFloat(oRing, "x")) + fabs(w.y - GetLocalFloat(oRing, "y")) > 0.15)
        {
            SetLocalFloat(oRing, "x", w.x);
            SetLocalFloat(oRing, "y", w.y);
            Mark_Glide(oRing, OBJECT_VISUAL_TRANSFORM_TRANSLATE_X, w.x, 0.4);
            Mark_Glide(oRing, OBJECT_VISUAL_TRANSFORM_TRANSLATE_Y, w.y, 0.4);
        }
    }
}
