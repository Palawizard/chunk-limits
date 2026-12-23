package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.core.ModInfo;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import net.minecraft.network.protocol.game.ClientboundSetEntityDataPacket;
import net.minecraft.network.protocol.game.ClientboundSetPlayerTeamPacket;
import net.minecraft.network.syncher.EntityDataSerializers;
import net.minecraft.network.syncher.SynchedEntityData;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.scores.PlayerTeam;
import net.minecraft.world.scores.Scoreboard;

/**
 * The game's glowing outline on the entities of a marker set, for one player only (CMD-04): the
 * client draws it on the entity itself, so it follows its moves. The player gets the entities'
 * shared flags with the glowing one added, and a team that makes the outline gold. The entities and
 * the scoreboard of the server never change.
 */
final class EntityGlow {
    /** The index of {@code Entity.DATA_SHARED_FLAGS_ID}, the first value every entity defines. */
    private static final int SHARED_FLAGS = 0;

    private static final byte GLOWING = 0x40;

    private final ServerLevel level;
    private final List<UUID> entities = new ArrayList<>();
    private final PlayerTeam team = new PlayerTeam(new Scoreboard(), ModInfo.MOD_ID + ".show");

    EntityGlow(ServerLevel level, List<Entity> targets) {
        this.level = level;
        GlowTeam.gold(team);
        for (Entity entity : targets) {
            entities.add(entity.getUUID());
            // An entity has one team on the client: one that is in a team keeps it, and glows in its colour.
            if (entity.getTeam() == null) {
                team.getPlayers().add(entity.getScoreboardName());
            }
        }
    }

    void start(ServerPlayer player) {
        player.connection.send(ClientboundSetPlayerTeamPacket.createAddOrModifyPacket(team, true));
        refresh(player);
    }

    /**
     * Sends the outline again: the game sends an entity's own flags, without it, when one of them
     * changes (on fire, sprinting) and when the entity comes back into the player's view.
     */
    void refresh(ServerPlayer player) {
        sendFlags(player, GLOWING);
    }

    void stop(ServerPlayer player) {
        player.connection.send(ClientboundSetPlayerTeamPacket.createRemovePacket(team));
        sendFlags(player, (byte) 0);
    }

    private void sendFlags(ServerPlayer player, byte added) {
        if (player.level() != level) {
            return;
        }
        for (UUID uuid : entities) {
            Entity entity = level.getEntity(uuid);
            if (entity != null) {
                byte flags = (byte) (sharedFlags(entity) | added);
                player.connection.send(new ClientboundSetEntityDataPacket(
                        entity.getId(),
                        List.of(new SynchedEntityData.DataValue<>(SHARED_FLAGS, EntityDataSerializers.BYTE, flags))));
            }
        }
    }

    private static byte sharedFlags(Entity entity) {
        List<SynchedEntityData.DataValue<?>> values = entity.getEntityData().getNonDefaultValues();
        if (values != null) {
            for (SynchedEntityData.DataValue<?> value : values) {
                if (value.id() == SHARED_FLAGS) {
                    return (Byte) value.value();
                }
            }
        }
        return 0;
    }
}
