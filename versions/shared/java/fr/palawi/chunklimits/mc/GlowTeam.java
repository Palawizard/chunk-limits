package fr.palawi.chunklimits.mc;

import net.minecraft.ChatFormatting;
import net.minecraft.world.scores.PlayerTeam;

/** The colour of the outline of a team's entities; one copy per version that changes how it is set. */
final class GlowTeam {
    private GlowTeam() {}

    static void gold(PlayerTeam team) {
        team.setColor(ChatFormatting.GOLD);
    }
}
