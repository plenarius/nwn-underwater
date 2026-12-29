/// @file   uw_c_config.nss
/// @brief  nwn-underwater: every number you may want to change. Compile all uw_ scripts again after a change.
///
/// What belongs to one area (the water's height, the bed's shape) is not here: tools/swimfloor.py writes it into the area
/// as local variables:
///   int    uw_area      1: people dive here
///   float  uw_surface   the height of the water's surface
///   int    uw_cols, uw_rows, float uw_cell    the bed's grid: cells across, cells down, and a cell's size in metres
///   string uw_bed_0 ... one per row of the grid, from the south: four characters a cell, the drawn bed's height in tenths
///                       of a metre
///   int    uw_max       optional: the most sharks and the like at one time

// --- the swimmer ---------------------------------------------------------------------------------------------------
const float UW_NECK = 0.9;       // someone at the surface: their feet are drawn this far under it
const float UW_ROOM = 0.8;       // the feet's least height over the bed
const float UW_FALL = 2.6;       // straight up or down, metres a second
const float UW_SLOPE = 40.0;     // an angled dive, degrees under level
const float UW_WEIGHT = 0.45;    // seconds for the speed to come most of the way to what is asked
const float UW_BRAKE = 0.45;     // seconds left to the surface or the bed at any moment of slowing down
const float UW_SINK = 0.7;       // a dead body to the bed, metres a second
const float UW_LAID = 0.15;      // the settled dead pose holds the back this far over the feet's place

// --- the keys, as the client's drive flags --------------------------------------------------------------------------
const int UW_KEY_DOWN = 4;       // strafe left: Q
const int UW_KEY_UP = 8;         // strafe right: E

// --- rows and slots: change them when something of yours is there already -------------------------------------------
const int UW_WATER = 24;         // surfacemat.2da: the swim floor
const int UW_BODY = 45;          // phenotype.2da: the swim body, and the one for the large phenotype. The number is also
const int UW_BODY_LARGE = 87;    //   part of the body models' names (pmh45.mdl), so these two are not easily changed
const int UW_MARK_FIRST = 16521; // placeables.2da: two rows from here, the feet and the ring that show an edge to dive from
const int UW_FX_FIRST = 9960;    // visualeffects.2da: ten rows from here
const int UW_THING_FIRST = 16500; // placeables.2da: the three shoals are the first three
const int UW_AUDIO = 8;          // AUDIOSTREAM_IDENTIFIER_8: the hush of the deep
// The player's shader slot the water uses. The shaders have the same choice in shaders/inc_uw_water.shd (UW_SLOT).
int Uw_Slot() { return SHADER_UNIFORM_6; }

// --- sharks ---------------------------------------------------------------------------------------------------------
const int UW_SHARK_HP = 40;          // hit points a shark gets on top of its blueprint's,
const int UW_SHARK_HP_LEVEL = 3;     //   and for each level of the first player online
const int UW_BITE_HIT = 4;           // a bite: d20 + this + the bitten one's level against their AC,
const int UW_BITE_DAMAGE = 2;        //   for d8 + this + half that level
const float UW_AGAIN = 45.0;         // seconds until a dead one is replaced
const int UW_MOST = 12;              // creatures in one area, when it has no uw_max

// The NWNX events uw_event listens to. DRIVE comes from our patch (nwnx/); without it the keys are read from the motion.
const string UW_EV_WALK = "NWNX_ON_INPUT_WALK_TO_WAYPOINT_BEFORE";
const string UW_EV_ATTACK = "NWNX_ON_INPUT_ATTACK_OBJECT_BEFORE";
const string UW_EV_DRIVE = "NWNX_ON_INPUT_DRIVE_BEFORE";
const string UW_EV_ROUND = "NWNX_ON_START_COMBAT_ROUND_BEFORE";
const string UW_EV_LEAVE = "NWNX_ON_CLIENT_DISCONNECT_BEFORE";

void Uw_Log(string s) { WriteTimestampedLogEntry("nwn-underwater: " + s); }
