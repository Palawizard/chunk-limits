package fr.palawi.chunklimits.testmod.forge;

import fr.palawi.chunklimits.testmod.CqFakePlayer;
import fr.palawi.chunklimits.testmod.CqTestCommands;
import net.minecraftforge.common.MinecraftForge;
import net.minecraftforge.event.RegisterCommandsEvent;
import net.minecraftforge.event.entity.EntityJoinLevelEvent;
import net.minecraftforge.event.entity.EntityTravelToDimensionEvent;
import net.minecraftforge.fml.common.Mod;
import org.slf4j.LoggerFactory;

/** The test mod of the Forge bands from 1.20.2 to 1.21.5, see {@link CqTestCommands}. Dev only. */
@Mod("cqtest")
public final class CqTestForge {
    public CqTestForge() {
        MinecraftForge.EVENT_BUS.addListener((RegisterCommandsEvent event) ->
                CqTestCommands.register(event.getDispatcher(), CqFakePlayer::create));
        MinecraftForge.EVENT_BUS.addListener(
                (EntityJoinLevelEvent event) -> CqTestCommands.onEntityJoin(event.getEntity()));
        MinecraftForge.EVENT_BUS.addListener((EntityTravelToDimensionEvent event) -> {
            if (CqTestCommands.staysInDimension(event.getEntity())) {
                event.setCanceled(true);
            }
        });
        LoggerFactory.getLogger("cqtest").info("[cqtest] loaded on forge");
    }
}
