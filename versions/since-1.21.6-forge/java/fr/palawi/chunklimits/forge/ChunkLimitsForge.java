package fr.palawi.chunklimits.forge;

import fr.palawi.chunklimits.core.ModInfo;
import fr.palawi.chunklimits.mc.BandInfo;
import fr.palawi.chunklimits.mc.ChunkLimitsMod;
import net.minecraftforge.fml.common.Mod;
import net.minecraftforge.fml.javafmlmod.FMLJavaModLoadingContext;
import net.minecraftforge.fml.loading.FMLPaths;
import net.minecraftforge.server.permission.events.PermissionGatherEvent;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

@Mod(ModInfo.MOD_ID)
public final class ChunkLimitsForge {
    private static final Logger LOGGER = LoggerFactory.getLogger(ModInfo.MOD_ID);

    public ChunkLimitsForge(FMLJavaModLoadingContext context) {
        ForgePermissions permissions = new ForgePermissions();
        // Since EventBus 7, each event has its own bus.
        PermissionGatherEvent.Nodes.BUS.addListener(permissions::gather);
        String version = context.getContainer().getModInfo().getVersion().toString();
        ChunkLimitsMod.init(version, FMLPaths.CONFIGDIR.get(), permissions);
        LOGGER.info(ModInfo.loadedLine(BandInfo.LOADER, BandInfo.ID));
    }
}
