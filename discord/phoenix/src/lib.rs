//! Cinder for Discord Phoenix: makes Discord part of the desktop in ~/dotfiles.
//!
//! Built into Sunbird's plugin workspace by bin/sunbird-build (this folder is copied
//! in as plugins/cinder) and installed into Sunbird's plugins folder.
//!
//! The look: bin/apply-theme writes cinder.theme.css (every Mana token re-tinted from
//! the scheme, glass, square corners) into Sunbird's themes folder, and this plugin
//! applies it. Sunbird watches the file, so a scheme switch shows live. The fonts come
//! from fonts.txt, which apply-theme writes next to this file: the UI family, then the
//! code family.
//!
//! It also takes out the DM list's Nitro, Shop and Quests rows and the message box's
//! Gift button.

use std::cell::RefCell;

use sunbird::plugin::{
   appearance::{
      Look,
      LookError,
      apply_theme,
      set_fonts,
   },
   log::{
      Level,
      write,
   },
   tweaks::{
      Held,
      hide,
   },
};

const THEME: &str = "cinder.theme.css";
const FONTS: &str = include_str!("../fonts.txt");
/// Views hidden for good: the DM list's upsell rows and the Gift button.
const HIDDEN: [&str; 4] = ["dm.nitro", "dm.shop", "dm.quests", "composer.gift"];

thread_local! {
   /// What this plugin shows. Dropping a look takes it back, so they live here.
   static LOOKS: RefCell<Vec<Look>> = const { RefCell::new(Vec::new()) };
   /// The same for the hidden views.
   static HELD: RefCell<Vec<Held>> = const { RefCell::new(Vec::new()) };
}

fn keep(what: &str, look: Result<Look, LookError>) {
   match look {
      Ok(look) => LOOKS.with_borrow_mut(|looks| looks.push(look)),
      Err(LookError::Failed(why)) => write(Level::Warn, &format!("{what}: {why}")),
      Err(LookError::NotOnThisPlatform) => {},
   }
}

struct Cinder;

#[sunbird_sdk::plugin(
   platform: "desktop",
   grants: [],
   description: "The Cinder desktop look, without Nitro, Shop, Quests or Gift",
   version: "0.1.0",
   author: "Cinder",
)]
impl Plugin for Cinder {
   async fn init() -> Result<(), String> {
      let mut fonts = FONTS.lines().map(str::trim);
      let (main, mono) = (fonts.next().unwrap_or(""), fonts.next().unwrap_or(""));
      keep("theme", apply_theme(THEME));
      keep("fonts", set_fonts(main, mono));
      for id in HIDDEN {
         match hide(id) {
            Ok(held) => HELD.with_borrow_mut(|all| all.push(held)),
            Err(err) => write(Level::Info, &format!("{id}: {}", err.name())),
         }
      }
      Ok(())
   }
}
