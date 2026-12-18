package fr.palawi.chunklimits.mc;

import fr.palawi.chunklimits.mixin.AbstractHorseAccessor;
import fr.palawi.chunklimits.mixin.BoatInvoker;
import fr.palawi.chunklimits.mixin.FallingBlockEntityAccessor;
import fr.palawi.chunklimits.mixin.ItemFrameInvoker;
import fr.palawi.chunklimits.mixin.LivingEntityInvoker;
import fr.palawi.chunklimits.mixin.MobEquipmentInvoker;
import net.minecraft.server.level.ServerLevel;
import net.minecraft.world.Container;
import net.minecraft.world.entity.Entity;
import net.minecraft.world.entity.EquipmentSlot;
import net.minecraft.world.entity.LivingEntity;
import net.minecraft.world.entity.Mob;
import net.minecraft.world.entity.animal.horse.AbstractHorse;
import net.minecraft.world.entity.boss.enderdragon.EnderDragon;
import net.minecraft.world.entity.boss.wither.WitherBoss;
import net.minecraft.world.entity.decoration.ArmorStand;
import net.minecraft.world.entity.decoration.HangingEntity;
import net.minecraft.world.entity.decoration.ItemFrame;
import net.minecraft.world.entity.item.FallingBlockEntity;
import net.minecraft.world.entity.monster.EnderMan;
import net.minecraft.world.entity.npc.InventoryCarrier;
import net.minecraft.world.entity.vehicle.AbstractMinecart;
import net.minecraft.world.entity.vehicle.Boat;
import net.minecraft.world.entity.vehicle.ContainerEntity;
import net.minecraft.world.entity.vehicle.MinecartTNT;
import net.minecraft.world.item.ItemStack;
import net.minecraft.world.item.Items;
import net.minecraft.world.level.GameRules;

/**
 * Removes an entity with what it carries (REM-01): its inventory, its equipment with a guaranteed
 * drop, and itself as an item for vehicles, decorations and falling blocks; no loot table and no experience.
 * Drops follow {@code doEntityDrops}, except what a chest boat or a container minecart holds, which
 * the game always drops. Each item is taken out once it is on the ground, before the game's own
 * routines run, which clear an inventory first or never: should a drop throw, the entity stays with
 * what it has not dropped yet. One copy per version.
 */
final class EntityDrops {
    private EntityDrops() {}

    /** The ender dragon and the wither: removing them would break the fight or its reward. */
    static boolean neverRemoved(Entity entity) {
        return entity instanceof EnderDragon || entity instanceof WitherBoss;
    }

    static void remove(Entity entity, ServerLevel level) {
        boolean drops = level.getGameRules().getBoolean(GameRules.RULE_DOENTITYDROPS);
        if (entity instanceof ContainerEntity container) {
            dropInventory(entity, container);
        }
        if (entity instanceof MinecartTNT minecart) {
            // destroy(DamageSource) would prime the TNT of a moving minecart.
            if (drops) {
                minecart.spawnAtLocation(new ItemStack(Items.TNT_MINECART));
            }
            minecart.discard();
        } else if (entity instanceof AbstractMinecart minecart) {
            // Removes the minecart, and drops it as an item under doEntityDrops.
            minecart.destroy(level.damageSources().generic());
        } else if (entity instanceof Boat boat) {
            // destroy only drops the boat, and the game checks doEntityDrops before it.
            boat.discard();
            if (drops) {
                ((BoatInvoker) boat).chunklimits$destroy(level.damageSources().generic());
            }
        } else if (entity instanceof HangingEntity hanging) {
            // Item frames and paintings check doEntityDrops themselves.
            if (hanging instanceof ItemFrame frame) {
                emptyFrame(frame, drops);
            }
            hanging.dropItem(null);
            hanging.discard();
        } else if (entity instanceof ArmorStand stand) {
            if (drops) {
                dropArmorStand(stand);
            }
            stand.discard();
        } else if (entity instanceof LivingEntity living) {
            if (drops) {
                dropCarried(living);
            }
            living.discard();
        } else if (entity instanceof FallingBlockEntity falling) {
            // As the game does for one that finds no place to land.
            if (drops && falling.dropItem && !((FallingBlockEntityAccessor) falling).chunklimits$cancelDrop()) {
                falling.spawnAtLocation(falling.getBlockState().getBlock());
            }
            falling.discard();
        } else {
            entity.discard();
        }
    }

    /**
     * The game empties the frame, then drops it, then drops its item, which would be lost should that
     * last drop throw. The item goes first here, with the same odds: never from a fixed frame, else by
     * the frame's drop chance. The map it shows always forgets the frame.
     */
    private static void emptyFrame(ItemFrame frame, boolean drops) {
        ItemFrameInvoker invoker = (ItemFrameInvoker) frame;
        ItemStack item = frame.getItem().copy();
        if (item.isEmpty()) {
            return;
        }
        if (drops
                && !invoker.chunklimits$fixed()
                && frame.level().getRandom().nextFloat() < invoker.chunklimits$dropChance()) {
            frame.spawnAtLocation(item);
        }
        // Before the frame is emptied: 1.20.1 finds the map through the item still in it.
        invoker.chunklimits$removeFramedMap(item);
        frame.setItem(ItemStack.EMPTY);
    }

    private static void dropInventory(Entity entity, Container inventory) {
        for (int slot = 0; slot < inventory.getContainerSize(); slot++) {
            entity.spawnAtLocation(inventory.getItem(slot));
            inventory.setItem(slot, ItemStack.EMPTY);
        }
    }

    private static void dropArmorStand(ArmorStand stand) {
        for (EquipmentSlot slot : EquipmentSlot.values()) {
            ItemStack item = stand.getItemBySlot(slot);
            if (!item.isEmpty()) {
                stand.spawnAtLocation(item);
                stand.setItemSlot(slot, ItemStack.EMPTY);
            }
        }
        stand.spawnAtLocation(new ItemStack(Items.ARMOR_STAND));
    }

    /**
     * What the mob carries outside its loot table: the inventory of villagers, piglins, allays and
     * horses, then the equipment it picked up or was given, then the block of an enderman, then the saddle
     * or the chest the game drops.
     */
    private static void dropCarried(LivingEntity living) {
        if (living instanceof InventoryCarrier carrier) {
            dropInventory(living, carrier.getInventory());
        }
        if (living instanceof AbstractHorse horse) {
            dropInventory(living, ((AbstractHorseAccessor) horse).chunklimits$inventory());
        }
        if (living instanceof Mob mob) {
            dropPreservedEquipment(mob);
        }
        if (living instanceof EnderMan enderman && enderman.getCarriedBlock() != null) {
            enderman.spawnAtLocation(enderman.getCarriedBlock().getBlock());
            enderman.setCarriedBlock(null);
        }
        // Last: a pig or a strider whose saddle the game drops keeps it on.
        ((LivingEntityInvoker) living).chunklimits$dropEquipment();
    }

    /** The equipment whose drop is guaranteed: a drop chance over 1. */
    private static void dropPreservedEquipment(Mob mob) {
        for (EquipmentSlot slot : EquipmentSlot.values()) {
            ItemStack item = mob.getItemBySlot(slot);
            if (!item.isEmpty() && ((MobEquipmentInvoker) mob).chunklimits$equipmentDropChance(slot) > 1.0f) {
                mob.spawnAtLocation(item);
                mob.setItemSlot(slot, ItemStack.EMPTY);
            }
        }
    }
}
