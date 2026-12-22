package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.level.block.TurtleEggBlock;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/**
 * Turtle eggs hatch: the block is removed first.
 */
@Mixin(TurtleEggBlock.class)
abstract class TurtleEggBlockMixin {
    @Inject(method = "randomTick", at = @At("HEAD"))
    private void chunklimits$enterHatch(CallbackInfo ci) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "randomTick", at = @At("RETURN"))
    private void chunklimits$exitHatch(CallbackInfo ci) {
        EntityAdds.TRACKER.exitSpared();
    }
}
