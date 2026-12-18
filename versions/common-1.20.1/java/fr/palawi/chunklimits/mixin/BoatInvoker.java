package fr.palawi.chunklimits.mixin;

import net.minecraft.world.damagesource.DamageSource;
import net.minecraft.world.entity.vehicle.Boat;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.gen.Invoker;

@Mixin(Boat.class)
public interface BoatInvoker {
    @Invoker("destroy")
    void chunklimits$destroy(DamageSource source);
}
