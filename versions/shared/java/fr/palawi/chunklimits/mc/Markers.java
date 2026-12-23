package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.action.RemovalOrder;
import fr.palawi.chunklimits.core.alert.AlertLine;
import fr.palawi.chunklimits.core.alert.MarkerLines;
import fr.palawi.chunklimits.core.count.ChunkKeys;
import fr.palawi.chunklimits.core.count.DimensionCounts;
import fr.palawi.chunklimits.core.incident.Incident;
import fr.palawi.chunklimits.core.incident.Position;
import fr.palawi.chunklimits.core.marker.MarkerSets;
import fr.palawi.chunklimits.core.rules.Rule;
import fr.palawi.chunklimits.core.rules.RuleKind;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import net.minecraft.nbt.CompoundTag;
import net.minecraft.nbt.FloatTag;
import net.minecraft.nbt.ListTag;
import net.minecraft.nbt.NbtUtils;
import net.minecraft.network.protocol.game.ClientboundAddEntityPacket;
import net.minecraft.network.protocol.game.ClientboundRemoveEntitiesPacket;
import net.minecraft.network.protocol.game.ClientboundSetEntityDataPacket;
import net.minecraft.network.syncher.SynchedEntityData;
import net.minecraft.server.MinecraftServer;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.server.network.ServerGamePacketListenerImpl;
import net.minecraft.world.entity.Display;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.EntityType;
import net.minecraft.world.level.block.Blocks;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.level.chunk.LevelChunk;
import net.minecraft.world.phys.Vec3;

/**
 * The markers of {@code /chunklimits show} (CMD-04), sent to one player's client only: a box around
 * each block, the game's outline on each entity ({@link EntityGlow}), and a label. The boxes and the
 * label are display entities built outside any level's entity list, never added to a level or saved,
 * so a crash leaves nothing in the world. The server removes a set at the end of its lifetime, on
 * {@code show off}, or when the player's next set replaces it. Lifetimes run on the server's tick
 * count, which goes on under {@code /tick freeze}.
 */
final class Markers {
    private static final int TICKS_PER_SECOND = 20;
    private static final int GLOW_REFRESH_TICKS = 10;
    private static final int GLOW_COLOR = 0xFFAA00;
    private static final float BOX_SIZE = 1.01f;
    private static final double LABEL_HEIGHT = 2.0;

    private final MarkerSets<UUID, Sent> sets = new MarkerSets<>();

    /** The answer to {@code show}, and whether it sent markers. */
    record Answer(AlertLine line, boolean shown) {}

    /** What a client got: the ids of its display entities, and the outlined entities, or null for a block rule. */
    private record Sent(ServerGamePacketListenerImpl connection, int[] ids, EntityGlow glow) {}

    /** Sends the player the markers of the incident, replacing their previous set. */
    Answer show(LimitServer state, ServerPlayer player, Incident incident) {
        ServerLevel level = (ServerLevel) player.level();
        if (!Ids.dimension(level).equals(incident.dimension())) {
            return new Answer(MarkerLines.otherDimension(incident), false);
        }
        int rule = state.config().rules().indexOf(incident.ruleName());
        if (rule < 0) {
            return new Answer(MarkerLines.ruleGone(incident), false);
        }
        Rule current = state.config().rules().get(rule);
        DimensionCounts<BlockState, EntityType<?>> dimension = state.dimension(level);
        long chunk = incident.chunk();
        LevelChunk loaded = level.getChunkSource().getChunkNow(ChunkKeys.x(chunk), ChunkKeys.z(chunk));
        boolean entities = current.kind() == RuleKind.ENTITIES;
        if (dimension.ignored()
                || !dimension.loaded(chunk)
                || loaded == null
                || (entities && !level.areEntitiesLoaded(chunk))) {
            return new Answer(MarkerLines.chunkNotLoaded(incident), false);
        }
        List<Entity> outlined = entities
                ? RemovalOrder.entities(ChunkScan.entities(state, level, chunk, rule), Entity::getUUID)
                : List.of();
        List<Vec3> boxed = entities ? List.of() : blockTargets(dimension, loaded, rule);
        int counted = outlined.size() + boxed.size();
        if (counted == 0) {
            return new Answer(MarkerLines.nothingCounted(incident), false);
        }
        int max = state.config().markersMaxPerShow();
        outlined = outlined.subList(0, Math.min(max, outlined.size()));
        boxed = boxed.subList(0, Math.min(max, boxed.size()));

        takeOff(player, sets.remove(player.getUUID()));
        int[] ids = new int[boxed.size() + 1];
        for (int i = 0; i < boxed.size(); i++) {
            ids[i] = send(player, box(level, boxed.get(i).add(0, (1 - BOX_SIZE) / 2, 0)));
        }
        Vec3 first = entities ? outlined.get(0).position() : boxed.get(0);
        Vec3 main = incident.position() == null ? first : bottomCentre(incident.position());
        String text = MarkerLines.label(incident, counted, current.limit());
        ids[boxed.size()] = send(player, label(level, main.add(0, LABEL_HEIGHT, 0), text));
        EntityGlow glow = entities ? new EntityGlow(level, outlined) : null;
        if (glow != null) {
            glow.start(player);
        }
        int seconds = state.config().markersLifetimeSeconds();
        sets.put(
                player.getUUID(),
                new Sent(player.connection, ids, glow),
                level.getServer().getTickCount() + (long) seconds * TICKS_PER_SECOND);
        return new Answer(MarkerLines.shown(incident, outlined.size() + boxed.size(), counted, seconds), true);
    }

    /** {@code show off}: removes the player's set from their client. */
    AlertLine hide(ServerPlayer player) {
        Sent sent = sets.remove(player.getUUID());
        takeOff(player, sent);
        return MarkerLines.removed(sent != null);
    }

    /** Removes the sets whose lifetime ended, and keeps the outlines of the others. */
    void tick(MinecraftServer server) {
        if (sets.isEmpty()) {
            return;
        }
        sets.expire(
                server.getTickCount(),
                (uuid, sent) -> takeOff(server.getPlayerList().getPlayer(uuid), sent));
        if (server.getTickCount() % GLOW_REFRESH_TICKS == 0) {
            sets.forEach((uuid, sent) -> {
                ServerPlayer player = server.getPlayerList().getPlayer(uuid);
                if (sent.glow() != null && hasMarkers(player, sent)) {
                    sent.glow().refresh(player);
                }
            });
        }
    }

    /**
     * Whether the player's client is still the one that got the set: one who left and came back has
     * a new client, without it.
     */
    private static boolean hasMarkers(ServerPlayer player, Sent sent) {
        return player != null && player.connection == sent.connection();
    }

    /**
     * Removes a set, if any, from the player's client. One who changed dimension dropped the display
     * entities with the old level, and their ids are unknown to it.
     */
    private static void takeOff(ServerPlayer player, Sent sent) {
        if (sent == null || !hasMarkers(player, sent)) {
            return;
        }
        player.connection.send(new ClientboundRemoveEntitiesPacket(sent.ids()));
        if (sent.glow() != null) {
            sent.glow().stop(player);
        }
    }

    /** The bottom centre of each counted block, in removal order (top first). */
    private static List<Vec3> blockTargets(
            DimensionCounts<BlockState, EntityType<?>> dimension, LevelChunk chunk, int rule) {
        List<Vec3> targets = new ArrayList<>();
        for (Position position : RemovalOrder.blocks(ChunkScan.blocks(dimension, chunk, rule))) {
            targets.add(bottomCentre(position));
        }
        return targets;
    }

    private static Vec3 bottomCentre(Position position) {
        return new Vec3(position.x() + 0.5, position.y(), position.z() + 0.5);
    }

    /** A glowing glass cube, a little larger than a block, its bottom centre at {@code at}. */
    private static Entity box(ServerLevel level, Vec3 at) {
        Display display = MarkerDisplays.block(level);
        CompoundTag tag = displayTag();
        tag.put("block_state", NbtUtils.writeBlockState(Blocks.GLASS.defaultBlockState()));
        CompoundTag transformation = new CompoundTag();
        transformation.put("translation", floats(-BOX_SIZE / 2, 0, -BOX_SIZE / 2));
        transformation.put("left_rotation", floats(0, 0, 0, 1));
        transformation.put("scale", floats(BOX_SIZE, BOX_SIZE, BOX_SIZE));
        transformation.put("right_rotation", floats(0, 0, 0, 1));
        tag.put("transformation", transformation);
        tag.putBoolean("Glowing", true);
        tag.putInt("glow_color_override", GLOW_COLOR);
        MarkerDisplays.load(display, tag);
        display.setPos(at);
        return display;
    }

    /** A text that faces the viewer and shows through blocks (glowing does not apply to text). */
    private static Entity label(ServerLevel level, Vec3 at, String text) {
        Display display = MarkerDisplays.text(level);
        CompoundTag tag = displayTag();
        tag.put("text", MarkerDisplays.plainText(text));
        tag.putString("billboard", "center");
        tag.putBoolean("see_through", true);
        // Read without a check for its presence: a missing key logs a decoding error.
        tag.putString("alignment", "center");
        MarkerDisplays.load(display, tag);
        display.setPos(at);
        return display;
    }

    /** Full brightness, so a marker inside a block or in the dark is not drawn black. */
    private static CompoundTag displayTag() {
        CompoundTag tag = new CompoundTag();
        CompoundTag brightness = new CompoundTag();
        brightness.putInt("block", 15);
        brightness.putInt("sky", 15);
        tag.put("brightness", brightness);
        return tag;
    }

    private static ListTag floats(float... values) {
        ListTag list = new ListTag();
        for (float value : values) {
            list.add(FloatTag.valueOf(value));
        }
        return list;
    }

    /**
     * Sends the entity and its data together: a display is not drawn before its data arrives. The
     * entity's id comes from the game's entity counter, so it never meets a real entity's.
     */
    private static int send(ServerPlayer player, Entity entity) {
        player.connection.send(new ClientboundAddEntityPacket(
                entity.getId(),
                entity.getUUID(),
                entity.getX(),
                entity.getY(),
                entity.getZ(),
                0.0f,
                0.0f,
                entity.getType(),
                0,
                Vec3.ZERO,
                0.0));
        List<SynchedEntityData.DataValue<?>> data = entity.getEntityData().getNonDefaultValues();
        if (data != null) {
            player.connection.send(new ClientboundSetEntityDataPacket(entity.getId(), data));
        }
        return entity.getId();
    }
}
