package fr.palawi.chunklimits.testmod.forge;

import fr.palawi.chunklimits.testmod.CqFakePlayer;
import fr.palawi.chunklimits.testmod.CqTestCommands;
import net.minecraftforge.event.RegisterCommandsEvent;
import net.minecraftforge.event.entity.EntityJoinLevelEvent;
import net.minecraftforge.event.entity.EntityTravelToDimensionEvent;
import net.minecraftforge.fml.common.Mod;
import org.slf4j.LoggerFactory;

/** The test mod of the Forge bands from 1.21.6 on, see {@link CqTestCommands}. Dev only. */
@Mod("cqtest")
public final class CqTestForge {
    public CqTestForge() {
        RegisterCommandsEvent.BUS.addListener(
                (RegisterCommandsEvent event) -> CqTestCommands.register(event.getDispatcher(), CqFakePlayer::create));
        EntityJoinLevelEvent.BUS.addListener((EntityJoinLevelEvent event) -> {
            CqTestCommands.onEntityJoin(event.getEntity());
        });
        // True cancels the event.
        EntityTravelToDimensionEvent.BUS.addListener(
                (EntityTravelToDimensionEvent event) -> CqTestCommands.staysInDimension(event.getEntity()));
        LoggerFactory.getLogger("cqtest").info("[cqtest] loaded on forge");
    }
}
