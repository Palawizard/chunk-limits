package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.level.block.SnifferEggBlock;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/**
 * A sniffer egg hatches: the block is removed first.
 */
@Mixin(SnifferEggBlock.class)
abstract class SnifferEggBlockMixin {
    @Inject(method = "tick", at = @At("HEAD"))
    private void chunklimits$enterHatch(CallbackInfo ci) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "tick", at = @At("RETURN"))
    private void chunklimits$exitHatch(CallbackInfo ci) {
        EntityAdds.TRACKER.exitSpared();
    }
}
