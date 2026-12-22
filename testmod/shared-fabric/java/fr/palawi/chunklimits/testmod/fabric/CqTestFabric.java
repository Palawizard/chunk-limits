package fr.palawi.chunklimits.testmod.fabric;

import fr.palawi.chunklimits.testmod.CqTestCommands;
import net.fabricmc.api.ModInitializer;
import net.fabricmc.loader.api.FabricLoader;
import org.slf4j.LoggerFactory;

/** The test mod of the Fabric bands, see {@link CqTestCommands}: its mixins stand for the loader events. Dev only. */
public final class CqTestFabric implements ModInitializer {
    @Override
    public void onInitialize() {
        if (FabricLoader.getInstance().isModLoaded("fabric-permissions-api-v0")) {
            CqTestPermissions.register();
        }
        LoggerFactory.getLogger("cqtest").info("[cqtest] loaded on fabric");
    }
}
