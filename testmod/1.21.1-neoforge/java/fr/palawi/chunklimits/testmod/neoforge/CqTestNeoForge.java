package fr.palawi.chunklimits.testmod.neoforge;

import fr.palawi.chunklimits.testmod.CqTestCommands;
import net.neoforged.fml.common.Mod;
import net.neoforged.neoforge.common.NeoForge;
import net.neoforged.neoforge.common.util.FakePlayerFactory;
import net.neoforged.neoforge.event.RegisterCommandsEvent;
import net.neoforged.neoforge.event.entity.EntityJoinLevelEvent;
import org.slf4j.LoggerFactory;

/** The test mod of the NeoForge 1.21.1 band, see {@link CqTestCommands}. Dev only. */
@Mod("cqtest")
public final class CqTestNeoForge {
    public CqTestNeoForge() {
        NeoForge.EVENT_BUS.addListener((RegisterCommandsEvent event) ->
                CqTestCommands.register(event.getDispatcher(), FakePlayerFactory::getMinecraft));
        NeoForge.EVENT_BUS.addListener((EntityJoinLevelEvent event) -> CqTestCommands.onEntityJoin(event.getEntity()));
        LoggerFactory.getLogger("cqtest").info("[cqtest] loaded on neoforge 1.21.1");
    }
}
