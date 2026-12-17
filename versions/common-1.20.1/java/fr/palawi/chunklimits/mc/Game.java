package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.alert.AlertLine;
import fr.palawi.chunklimits.mixin.MobLeashAccessor;
import net.minecraft.ChatFormatting;
import net.minecraft.commands.CommandSourceStack;
import net.minecraft.network.chat.ClickEvent;
import net.minecraft.network.chat.Component;
import net.minecraft.network.chat.HoverEvent;
import net.minecraft.network.chat.MutableComponent;
import net.minecraft.network.chat.Style;
import net.minecraft.resources.ResourceLocation;
import net.minecraft.server.MinecraftServer;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.Mob;
import net.minecraft.world.level.Level;
import net.minecraft.world.level.levelgen.Heightmap;

/** Calls whose signature changes between Minecraft versions; one copy per version. */
public final class Game {
    private Game() {}

    public static boolean allowed(CommandSourceStack source, int level) {
        return source.hasPermission(level);
    }

    public static boolean hasOpLevel(ServerPlayer player, int level) {
        return player.hasPermissions(level);
    }

    /** A chat line of the core as a component, with its colours, click actions and hovers. */
    public static Component component(AlertLine line) {
        MutableComponent out = Component.empty();
        for (AlertLine.Part part : line.parts()) {
            Style style =
                    Style.EMPTY.withColor(ChatFormatting.valueOf(part.color().name()));
            if (part.click() != null) {
                ClickEvent.Action action = switch (part.click().action()) {
                    case RUN_COMMAND -> ClickEvent.Action.RUN_COMMAND;
                    case COPY_TO_CLIPBOARD -> ClickEvent.Action.COPY_TO_CLIPBOARD;
                };
                style = style.withClickEvent(new ClickEvent(action, part.click().value()));
            }
            if (part.hover() != null) {
                style = style.withHoverEvent(
                        new HoverEvent(HoverEvent.Action.SHOW_TEXT, Component.literal(part.hover())));
            }
            out.append(Component.literal(part.text()).setStyle(style));
        }
        return out;
    }

    /** Moves a player to another place, in any level, keeping where they look. */
    public static void teleport(ServerPlayer player, ServerLevel level, double x, double y, double z) {
        float yaw = player.getYRot();
        float pitch = player.getXRot();
        // A sleeping player would be put back beside the bed on waking up. Waking turns them to it.
        if (player.isSleeping()) {
            player.stopSleepInBed(true, true);
        }
        player.teleportTo(level, x, y, z, yaw, pitch);
    }

    /** The y above the highest motion-blocking block of a column, its chunk loaded first. */
    public static int surface(ServerLevel level, int x, int z) {
        level.getChunk(x >> 4, z >> 4);
        return level.getHeight(Heightmap.Types.MOTION_BLOCKING, x, z);
    }

    /**
     * Whether the entity is on a lead (RULE-02); only mobs are in this version. A mob loaded from disk
     * only finds its lead holder at its first tick, after it is added; until then it has the saved
     * holder alone.
     */
    public static boolean leashed(Entity entity) {
        return entity instanceof Mob mob
                && (mob.isLeashed() || ((MobLeashAccessor) mob).chunklimits$leashInfoTag() != null);
    }

    /** The game always runs: {@code /tick freeze} came with 1.20.3. */
    public static boolean runsNormally(MinecraftServer server) {
        return true;
    }

    /** A resource id already checked by the config ({@code namespace:path}). */
    public static ResourceLocation id(String id) {
        return new ResourceLocation(id);
    }

    public static String dimensionId(Level level) {
        return level.dimension().location().toString();
    }
}
