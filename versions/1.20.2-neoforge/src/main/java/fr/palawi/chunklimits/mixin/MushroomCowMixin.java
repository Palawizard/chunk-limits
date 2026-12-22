package fr.palawi.chunklimits.mixin;

import fr.palawi.chunklimits.mc.EntityAdds;
import java.util.List;
import net.minecraft.sounds.SoundSource;
import net.minecraft.world.entity.animal.MushroomCow;
import net.minecraft.world.item.ItemStack;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;

/**
 * A sheared mooshroom becomes a cow without {@code convertTo}: the mooshroom is removed first. NeoForge
 * 1.20.2, as Forge, moves the body of {@code shear}, which a dispenser calls, to {@code shearInternal}, which a
 * player's shears reach through {@code onSheared}; from 1.20.4 both call {@code shear} again.
 */
@Mixin(MushroomCow.class)
abstract class MushroomCowMixin {
    @Inject(method = "shearInternal", at = @At("HEAD"))
    private void chunklimits$enterShear(SoundSource source, CallbackInfoReturnable<List<ItemStack>> cir) {
        EntityAdds.TRACKER.enterSpared();
    }

    @Inject(method = "shearInternal", at = @At("RETURN"))
    private void chunklimits$exitShear(SoundSource source, CallbackInfoReturnable<List<ItemStack>> cir) {
        EntityAdds.TRACKER.exitSpared();
    }
}
