package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.level.block.FrogspawnBlock;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/**
 * Frogspawn hatches into tadpoles: the block is removed first.
 */
@Mixin(FrogspawnBlock.class)
abstract class FrogspawnBlockMixin {
    @Inject(method = "spawnTadpoles", at = @At("HEAD"))
    private void chunklimits$enterHatch(CallbackInfo ci) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "spawnTadpoles", at = @At("RETURN"))
    private void chunklimits$exitHatch(CallbackInfo ci) {
        EntityAdds.TRACKER.exitSpared();
    }
}
