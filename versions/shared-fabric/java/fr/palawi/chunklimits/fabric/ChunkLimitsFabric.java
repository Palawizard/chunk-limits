package fr.palawi.chunklimits.fabric;

import fr.palawi.chunklimits.core.ModInfo;
import fr.palawi.chunklimits.mc.BandInfo;
import fr.palawi.chunklimits.mc.ChunkLimitsMod;
import fr.palawi.chunklimits.mc.PermissionCheck;
import net.fabricmc.api.ModInitializer;
import net.fabricmc.loader.api.FabricLoader;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

public final class ChunkLimitsFabric implements ModInitializer {
    private static final Logger LOGGER = LoggerFactory.getLogger(ModInfo.MOD_ID);
    private static final String PERMISSIONS_API = "fabric-permissions-api-v0";

    @Override
    public void onInitialize() {
        FabricLoader loader = FabricLoader.getInstance();
        String version = loader.getModContainer(ModInfo.MOD_ID)
                .map(mod -> mod.getMetadata().getVersion().getFriendlyString())
                .orElseThrow(() -> new IllegalStateException("No mod container for " + ModInfo.MOD_ID + "."));
        // FabricPermissions links to the API: it is only loaded when a mod brings it.
        PermissionCheck permissions =
                loader.isModLoaded(PERMISSIONS_API) ? new FabricPermissions() : PermissionCheck.OP_LEVELS;
        ChunkLimitsMod.init(version, loader.getConfigDir(), permissions);
        LOGGER.info(ModInfo.loadedLine(BandInfo.LOADER, BandInfo.ID));
    }
}
