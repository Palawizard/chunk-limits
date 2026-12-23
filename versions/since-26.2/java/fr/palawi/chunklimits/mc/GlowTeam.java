package fr.palawi.chunklimits.mc;

import java.util.Optional;
import net.minecraft.world.scores.PlayerTeam;
import net.minecraft.world.scores.TeamColor;

/** The colour of the outline of a team's entities; one copy per version that changes how it is set. */
final class GlowTeam {
    private GlowTeam() {}

    static void gold(PlayerTeam team) {
        team.setColor(Optional.of(TeamColor.GOLD));
    }
}
