package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.world.level.block.WeatheringCopperGolemStatueBlock;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * An axe turns a statue back into its copper golem: the statue is removed anyway.
 */
@Mixin(WeatheringCopperGolemStatueBlock.class)
abstract class WeatheringCopperGolemStatueBlockMixin {
    @Inject(method = "useItemOn", at = @At("HEAD"))
    private void chunklimits$enterUse(CallbackInfoReturnable<?> cir) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "useItemOn", at = @At("RETURN"))
    private void chunklimits$exitUse(CallbackInfoReturnable<?> cir) {
        EntityAdds.TRACKER.exitSpared();
    }
}
