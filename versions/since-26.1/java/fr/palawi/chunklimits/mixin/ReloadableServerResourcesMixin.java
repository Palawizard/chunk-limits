package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.LimitServer;
import net.minecraft.server.ReloadableServerResources;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/** Tags are bound again after a datapack reload ({@code /reload}). */
@Mixin(ReloadableServerResources.class)
abstract class ReloadableServerResourcesMixin {
    @Inject(method = "updateComponentsAndStaticRegistryTags()V", at = @At("TAIL"))
    private void chunklimits$tagsUpdated(CallbackInfo ci) {
        LimitServer.tagsChanged();
    }
}
