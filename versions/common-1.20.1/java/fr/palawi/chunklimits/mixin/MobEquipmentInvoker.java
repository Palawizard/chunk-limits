package fr.palawi.chunklimits.mixin;

import net.minecraft.world.entity.EquipmentSlot;
import net.minecraft.world.entity.Mob;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.gen.Invoker;

@Mixin(Mob.class)
public interface MobEquipmentInvoker {
    @Invoker("getEquipmentDropChance")
    float chunklimits$equipmentDropChance(EquipmentSlot slot);
}
