package fr.palawi.chunklimits.neoforge;

import fr.palawi.chunklimits.core.ModInfo;
import fr.palawi.chunklimits.mc.BandInfo;
import fr.palawi.chunklimits.mc.ChunkLimitsMod;
import net.neoforged.fml.ModContainer;
import net.neoforged.fml.common.Mod;
import net.neoforged.fml.loading.FMLPaths;
import net.neoforged.neoforge.common.NeoForge;
import net.neoforged.neoforge.server.permission.events.PermissionGatherEvent;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

@Mod(ModInfo.MOD_ID)
public final class ChunkLimitsNeoForge {
    private static final Logger LOGGER = LoggerFactory.getLogger(ModInfo.MOD_ID);

    public ChunkLimitsNeoForge(ModContainer container) {
        NeoForgePermissions permissions = new NeoForgePermissions();
        NeoForge.EVENT_BUS.addListener(PermissionGatherEvent.Nodes.class, permissions::gather);
        ChunkLimitsMod.init(container.getModInfo().getVersion().toString(), FMLPaths.CONFIGDIR.get(), permissions);
        LOGGER.info(ModInfo.loadedLine(BandInfo.LOADER, BandInfo.ID));
    }
}
