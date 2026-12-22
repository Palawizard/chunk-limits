package fr.palawi.chunklimits.testmod.fabric;

import com.mojang.authlib.GameProfile;
import java.util.UUID;
import net.minecraft.server.level.ClientInformation;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.server.level.ServerPlayer;

/** A player of no client, as a machine of another mod makes one to place a block. */
public final class CqFakePlayer {
    private static final GameProfile PROFILE =
            new GameProfile(UUID.fromString("41c82c87-7afb-4024-ba57-13d2c99cae77"), "[Minecraft]");

    private CqFakePlayer() {}

    public static ServerPlayer create(ServerLevel level) {
        return new ServerPlayer(level.getServer(), level, PROFILE, ClientInformation.createDefault());
    }
}
