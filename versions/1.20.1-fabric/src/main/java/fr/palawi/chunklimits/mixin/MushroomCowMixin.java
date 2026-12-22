package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import net.minecraft.sounds.SoundSource;
import net.minecraft.world.entity.animal.MushroomCow;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

/** A sheared mooshroom becomes a cow without {@code convertTo}: the mooshroom is removed first. */
@Mixin(MushroomCow.class)
abstract class MushroomCowMixin {
    @Inject(method = "shear", at = @At("HEAD"))
    private void chunklimits$enterShear(SoundSource source, CallbackInfo ci) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "shear", at = @At("RETURN"))
    private void chunklimits$exitShear(SoundSource source, CallbackInfo ci) {
        EntityAdds.TRACKER.exitSpared();
    }
}
