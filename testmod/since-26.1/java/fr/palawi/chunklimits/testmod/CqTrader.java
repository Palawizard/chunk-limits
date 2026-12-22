package fr.palawi.chunklimits.testmod;

import net.minecraft.server.MinecraftServer;
import net.minecraft.world.entity.npc.wanderingtrader.WanderingTraderSpawner;

/** The spawner of the wandering trader; one copy per version that changes what it needs. */
final class CqTrader {
    private CqTrader() {}

    static WanderingTraderSpawner spawner(MinecraftServer server) {
        return new WanderingTraderSpawner(server.getDataStorage());
    }
}
