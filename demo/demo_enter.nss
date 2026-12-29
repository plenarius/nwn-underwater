// The demo module's OnClientEnter: what to do, and strength enough for a shark.
void main()
{
    object p = GetEnteringObject();
    if (!GetIsPC(p))
        return;
    if (GetXP(p) < 15000)
        SetXP(p, 15000);
    DelayCommand(4.0, SendMessageToPC(p, "Walk north into the sea. In the water: Q down, E up, W with either at a slope. The wreck is straight ahead. Click a shark to fight it."));
    DelayCommand(8.0, SendMessageToPC(p, "Or run off the end of one of the two rocks. Say dive, ball, pole or flail to choose how you leap."));
}
