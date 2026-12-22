package fr.palawi.chunklimits.forge;

import fr.palawi.chunklimits.core.ModInfo;
import fr.palawi.chunklimits.mc.BandInfo;
import fr.palawi.chunklimits.mc.ChunkLimitsMod;
import net.minecraftforge.common.MinecraftForge;
import net.minecraftforge.fml.ModList;
import net.minecraftforge.fml.common.Mod;
import net.minecraftforge.fml.loading.FMLPaths;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

@Mod(ModInfo.MOD_ID)
public final class ChunkLimitsForge {
    private static final Logger LOGGER = LoggerFactory.getLogger(ModInfo.MOD_ID);

    public ChunkLimitsForge() {
        String version = ModList.get()
                .getModContainerById(ModInfo.MOD_ID)
                .map(mod -> mod.getModInfo().getVersion().toString())
                .orElseThrow(() -> new IllegalStateException("No mod container for " + ModInfo.MOD_ID + "."));
        ForgePermissions permissions = new ForgePermissions();
        MinecraftForge.EVENT_BUS.addListener(permissions::gather);
        ChunkLimitsMod.init(version, FMLPaths.CONFIGDIR.get(), permissions);
        LOGGER.info(ModInfo.loadedLine(BandInfo.LOADER, BandInfo.ID));
    }
}
